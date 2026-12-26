#!/bin/bash
# linux-merge.sh - make the shared, signed D-Modem repositories for apt,
# dnf/zypper and pacman from the Linux packages of the D-Modem projects.
#
# Usage: linux-merge.sh
#
# Run it from the repository root on Ubuntu, with apt-utils, createrepo-c,
# rpm, gnupg and Docker. The script reads:
#   src/<project>/linux/*.deb, *.rpm, *.pkg.tar.zst   the packages of each project
# and writes:
#   out/linux/deb/    apt: dists/stable/ and pool/main/
#   out/linux/rpm/    dnf and zypper: one folder for each $basearch, and d-modem.repo
#   out/linux/arch/   pacman: one folder for each $arch
#   out/linux/keys/   the public key
#
# Environment:
#   PKG_GPG_PRIVATE_KEY  The armored private key. Required.
#   PKG_GPG_PASSPHRASE   Its passphrase (empty: none).
#   KEEP                 How many versions of each package to keep
#                        (default 2: GitHub Pages limits the size).
#   BASE_URL             The URL of out/linux (default
#                        https://d-modem.github.io/linux).
#   PUBKEY               The public key file (default
#                        tools/d-modem-packages.asc). A test with a
#                        throwaway key sets it.
set -euo pipefail

KEEP=${KEEP:-2}
BASE_URL=${BASE_URL:-https://d-modem.github.io/linux}
OUT=out/linux
PUBKEY=${PUBKEY:-tools/d-modem-packages.asc}

[ -n "${PKG_GPG_PRIVATE_KEY:-}" ] || { echo "PKG_GPG_PRIVATE_KEY is not set" >&2; exit 1; }

# A keyring of its own, with the passphrase in a file that only gpg reads.
GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'rm -rf "$GNUPGHOME"' EXIT
printf '%s' "${PKG_GPG_PASSPHRASE:-}" > "$GNUPGHOME/pass"
printf '%s\n' "$PKG_GPG_PRIVATE_KEY" | gpg --batch --quiet --import
GPG=(gpg --batch --yes --pinentry-mode loopback --passphrase-file "$GNUPGHOME/pass")

# The secret must be the private half of the published key.
fpr=$(gpg --batch --with-colons --show-keys "$PUBKEY" | awk -F: '/^fpr:/ {print $10; exit}')
gpg --batch --with-colons --list-secret-keys "$fpr" >/dev/null 2>&1 || {
	echo "PKG_GPG_PRIVATE_KEY is not the private key of $PUBKEY ($fpr)" >&2
	exit 1
}

# version_key - print a file name with its version replaced by "@", so
# that the versions of one package and arch have the same key.
#   $1: the file name, for example dpbx_0.git20261223142407-1_amd64.deb.
version_key() {
	sed -E 's/[0-9]+\.git[0-9]+/@/' <<< "$1"
}

# prune - keep the newest $KEEP versions of each package in a folder.
#   $1: the folder.
prune() {
	local dir=$1 key
	for key in $(ls "$dir" | while read -r f; do version_key "$f"; done | sort -u); do
		ls "$dir" | while read -r f; do
			if [ "$(version_key "$f")" = "$key" ]; then echo "$f"; fi
		done | sort -rV | tail -n +$((KEEP + 1)) | while read -r old; do
			rm -f "$dir/$old"
		done
	done
}

# Collect the packages of the projects, then remove old versions.
rm -rf "$OUT"
mkdir -p "$OUT"/incoming "$OUT"/keys
cp "$PUBKEY" "$OUT"/keys/d-modem-packages.asc
find src -path '*/linux/*' -type f \( -name '*.deb' -o -name '*.rpm' -o -name '*.pkg.tar.zst' \) \
	-exec cp {} "$OUT"/incoming/ \;
prune "$OUT"/incoming

# apt: one suite, "stable", for all Debian and Ubuntu releases. The
# packages are static programs, so one build works on all releases.
deb=$OUT/deb
mkdir -p "$deb"/pool/main
cp "$OUT"/incoming/*.deb "$deb"/pool/main/ 2>/dev/null || true
deb_arches="amd64 i386 arm64 armhf"
(
	cd "$deb"
	for a in $deb_arches; do
		mkdir -p dists/stable/main/binary-"$a"
		apt-ftparchive --arch "$a" packages pool > dists/stable/main/binary-"$a"/Packages
		gzip -9kf dists/stable/main/binary-"$a"/Packages
	done
	apt-ftparchive \
		-o APT::FTPArchive::Release::Origin=D-Modem \
		-o APT::FTPArchive::Release::Label=D-Modem \
		-o APT::FTPArchive::Release::Suite=stable \
		-o APT::FTPArchive::Release::Codename=stable \
		-o "APT::FTPArchive::Release::Architectures=$deb_arches" \
		-o APT::FTPArchive::Release::Components=main \
		release dists/stable > dists/stable/Release
)
"${GPG[@]}" --local-user "$fpr" --clearsign -o "$deb"/dists/stable/InRelease "$deb"/dists/stable/Release
"${GPG[@]}" --local-user "$fpr" --armor --detach-sign -o "$deb"/dists/stable/Release.gpg "$deb"/dists/stable/Release

# rpm: a folder for each $basearch of dnf and zypper. The packages and
# the index (repomd.xml) are signed.
rpm=$OUT/rpm
for f in "$OUT"/incoming/*.rpm; do
	[ -f "$f" ] || continue
	case "$f" in
		*.x86_64.rpm) b=x86_64 ;;
		*.i386.rpm | *.i686.rpm) b=i386 ;;
		*.aarch64.rpm) b=aarch64 ;;
		*.armv7hl.rpm) b=armhfp ;;
		*) echo "linux-merge.sh: skipping $f: unknown arch"; continue ;;
	esac
	mkdir -p "$rpm/$b"
	cp "$f" "$rpm/$b"/
done
[ -z "$(ls "$rpm"/*/*.rpm 2>/dev/null)" ] || rpmsign --addsign \
	--define "_gpg_name $fpr" \
	--define "_gpg_sign_cmd_extra_args --pinentry-mode loopback --passphrase-file $GNUPGHOME/pass" \
	"$rpm"/*/*.rpm >/dev/null
for dir in "$rpm"/*/; do
	[ -d "$dir" ] || continue
	createrepo_c --quiet --no-database "$dir"
	"${GPG[@]}" --local-user "$fpr" --armor --detach-sign -o "$dir"repodata/repomd.xml.asc "$dir"repodata/repomd.xml
	cp "$PUBKEY" "$dir"repodata/repomd.xml.key
done
mkdir -p "$rpm"
cat > "$rpm"/d-modem.repo <<REPO
[d-modem]
name=D-Modem
baseurl=$BASE_URL/rpm/\$basearch
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=$BASE_URL/keys/d-modem-packages.asc
REPO

# pacman: a folder for each $arch, with a detached signature for each
# package and for the database. repo-add comes from an Arch container.
arch=$OUT/arch
for f in "$OUT"/incoming/*.pkg.tar.zst; do
	[ -f "$f" ] || continue
	a=$(basename "$f" .pkg.tar.zst)
	a=${a##*-}
	mkdir -p "$arch/$a"
	cp "$f" "$arch/$a"/
	"${GPG[@]}" --local-user "$fpr" --detach-sign -o "$arch/$a/$(basename "$f").sig" "$arch/$a/$(basename "$f")"
done
for dir in "$arch"/*/; do
	[ -d "$dir" ] || continue
	docker run --rm -v "$PWD/$dir:/repo" -w /repo archlinux:latest \
		sh -c 'repo-add --quiet d-modem.db.tar.gz *.pkg.tar.zst && chown -R '"$(id -u):$(id -g)"' .'
	# GitHub Pages does not serve symbolic links: copies in their place.
	for name in d-modem.db d-modem.files; do
		rm -f "$dir$name"
		cp "$dir$name.tar.gz" "$dir$name"
	done
	for name in d-modem.db d-modem.db.tar.gz; do
		"${GPG[@]}" --local-user "$fpr" --detach-sign -o "$dir$name.sig" "$dir$name"
	done
done

rm -r "$OUT"/incoming
find "$OUT" -type f | sort
