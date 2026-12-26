#!/bin/sh
# linux-repo-test.sh - add the D-Modem Linux repository to a clean
# container as docs/linux-packages.md tells, install dpbx, and check that
# the package manager checked the signatures.
#
# Usage: linux-repo-test.sh BASE
#
# Run it in a container of Debian or Ubuntu, Fedora or a RHEL clone,
# openSUSE or Arch Linux. BASE is the URL of the repositories, for
# example http://172.17.0.1:8088/linux for a test server. d-modem.repo
# has https://d-modem.github.io/linux: the script puts BASE in its place.
# No step turns off a signature check.
set -eu

base=${1:?usage: linux-repo-test.sh BASE}
site=https://d-modem.github.io/linux

# fail - print an error and stop.
fail() {
	echo "linux-repo-test.sh: $*" >&2
	exit 1
}

if command -v apt-get >/dev/null; then
	export DEBIAN_FRONTEND=noninteractive
	apt-get update -q && apt-get install -y -q curl ca-certificates
	install -d /etc/apt/keyrings
	curl -fsSL "$base/keys/d-modem-packages.asc" -o /etc/apt/keyrings/d-modem.asc
	echo "deb [signed-by=/etc/apt/keyrings/d-modem.asc] $base/deb stable main" > /etc/apt/sources.list.d/d-modem.list
	apt-get update -q 2>&1 | tee /tmp/update.log
	# apt marks a repository that it cannot check, and stops the install.
	! grep -q "NO_PUBKEY\|not signed" /tmp/update.log || fail "apt cannot check the signature"
	apt-get install -y -q dpbx
elif command -v dnf >/dev/null; then
	command -v curl >/dev/null || dnf install -y -q curl
	curl -fsSL "$base/rpm/d-modem.repo" | sed "s|$site|$base|g" > /etc/yum.repos.d/d-modem.repo
	grep -q '^gpgcheck=1' /etc/yum.repos.d/d-modem.repo || fail "d-modem.repo has no gpgcheck"
	dnf install -y -q dpbx
	rpm -q --qf '%{SIGPGP:pgpsig}%{RSAHEADER:pgpsig}\n' dpbx | grep -q 'Key ID' || fail "dpbx has no signature"
elif command -v zypper >/dev/null; then
	command -v curl >/dev/null || zypper --non-interactive install curl
	curl -fsSL "$base/rpm/d-modem.repo" | sed "s|$site|$base|g" > /etc/zypp/repos.d/d-modem.repo
	zypper --non-interactive --gpg-auto-import-keys refresh d-modem
	zypper --non-interactive install dpbx
elif command -v pacman >/dev/null; then
	pacman-key --init >/dev/null
	curl -fsSL "$base/keys/d-modem-packages.asc" -o /tmp/d-modem.asc
	pacman-key --add /tmp/d-modem.asc
	fpr=$(gpg --with-colons --show-keys /tmp/d-modem.asc | awk -F: '/^fpr:/ {print $10; exit}')
	pacman-key --lsign-key "$fpr"
	printf '\n[d-modem]\nSigLevel = Required\nServer = %s/arch/$arch\n' "$base" >> /etc/pacman.conf
	pacman -Syu --noconfirm dpbx
else
	fail "no known package manager"
fi

[ -x /usr/bin/dpbx ] || fail "dpbx is not installed"
dpbx -modules | grep -q . || fail "dpbx does not run"
echo "linux-repo-test.sh: $(. /etc/os-release && echo "$PRETTY_NAME"): dpbx installs from the signed repository"
