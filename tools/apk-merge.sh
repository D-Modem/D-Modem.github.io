#!/bin/sh
# apk-merge.sh - make the shared D-Modem apk repository of one Alpine
# branch from the apk repositories of the D-Modem projects.
#
# Usage: apk-merge.sh
#
# Run it in an Alpine container of the branch, so that the index has the
# format that the apk of this branch reads. The repository must be at
# /work. The script reads:
#   /work/src/<project>/<branch>/<name>/<arch>/*.apk   the published packages
#                                                      of each project
# and writes:
#   /work/out/apk/<branch>/d-modem/<arch>/             the shared repository
#
# Environment:
#   APK_BUILD_PRIVATE_KEY  The private signing key (PEM text). Required.
#                          The projects sign their packages with the same key.
#   ABUILD_KEY_NAME        The name of the key (default d-modem-alpine).
#   KEEP                   How many versions of each package to keep
#                          (default 1: GitHub Pages limits the size of
#                          the site, and each Alpine branch has a copy).
set -eu

WORK=/work
keyname=${ABUILD_KEY_NAME:-d-modem-alpine}
KEEP=${KEEP:-1}

case "$(cat /etc/alpine-release)" in
	*_alpha*) branch=edge ;;
	*) branch=v$(cut -d. -f1,2 /etc/alpine-release) ;;
esac

# pkginfo - print one field of the .PKGINFO of an .apk file.
#   $1: the .apk file.  $2: the field, for example pkgname.
pkginfo() {
	tar -xzOf "$1" .PKGINFO 2>/dev/null | sed -n "s/^$2 = //p" | head -n1
}

# prune - keep the newest $KEEP versions of each package in a folder.
#   $1: the folder.
prune() {
	local dir=$1 name
	for name in $(for f in "$dir"/*.apk; do pkginfo "$f" pkgname; done | sort -u); do
		for f in "$dir"/*.apk; do
			[ "$(pkginfo "$f" pkgname)" = "$name" ] && printf '%s %s\n' "$(pkginfo "$f" pkgver)" "$f"
		done | sort -rV | tail -n +$((KEEP + 1)) | while read -r _ver file; do
			rm -f "$file"
		done
	done
}

[ -n "${APK_BUILD_PRIVATE_KEY:-}" ] || { echo "APK_BUILD_PRIVATE_KEY is not set" >&2; exit 1; }
apk add --quiet abuild openssl
mkdir -p /root/.abuild
printf '%s\n' "$APK_BUILD_PRIVATE_KEY" > /root/.abuild/"$keyname"
chmod 600 /root/.abuild/"$keyname"
# The secret must be the private half of the published key.
openssl rsa -in /root/.abuild/"$keyname" -pubout 2>/dev/null |
	cmp -s - "$WORK"/tools/"$keyname".pub || {
	echo "APK_BUILD_PRIVATE_KEY does not match tools/$keyname.pub" >&2
	exit 1
}
# "apk index" checks the package signatures.
cp "$WORK"/tools/"$keyname".pub /etc/apk/keys/

for src in "$WORK"/src/*/"$branch"/*/*/; do
	[ -d "$src" ] || continue
	arch=$(basename "$src")
	dest=$WORK/out/apk/$branch/d-modem/$arch
	mkdir -p "$dest"
	for f in "$src"*.apk; do
		[ -f "$f" ] || continue
		# A package that another key signed cannot go in: apk would not
		# trust the repository.
		if tar -tzf "$f" 2>/dev/null | grep -qxF ".SIGN.RSA.$keyname.pub"; then
			cp "$f" "$dest"/
		else
			echo "apk-merge.sh: skipping $f: not signed with $keyname"
		fi
	done
done

for dest in "$WORK"/out/apk/"$branch"/d-modem/*/; do
	[ -d "$dest" ] || continue
	arch=$(basename "$dest")
	prune "$dest"
	echo "apk-merge.sh: $branch/d-modem/$arch: $(ls "$dest" | wc -l) packages"
	apk index --quiet --no-warnings --rewrite-arch "$arch" \
		--description "D-Modem $branch $(date -u +%Y-%m-%d)" \
		-o "$dest"/APKINDEX.tar.gz "$dest"/*.apk
	abuild-sign -k /root/.abuild/"$keyname" "$dest"/APKINDEX.tar.gz
done
