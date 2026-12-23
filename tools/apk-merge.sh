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
set -eu

WORK=/work
keyname=${ABUILD_KEY_NAME:-d-modem-alpine}

case "$(cat /etc/alpine-release)" in
	*_alpha*) branch=edge ;;
	*) branch=v$(cut -d. -f1,2 /etc/alpine-release) ;;
esac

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
	echo "apk-merge.sh: $branch/d-modem/$arch: $(ls "$dest" | wc -l) packages"
	apk index --quiet --no-warnings --rewrite-arch "$arch" \
		--description "D-Modem $branch $(date -u +%Y-%m-%d)" \
		-o "$dest"/APKINDEX.tar.gz "$dest"/*.apk
	abuild-sign -k /root/.abuild/"$keyname" "$dest"/APKINDEX.tar.gz
done
