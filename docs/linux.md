# Linux packages

The D-Modem Linux repositories have the packages of the suite for
Debian, Ubuntu, Fedora, RHEL, AlmaLinux, Rocky Linux, openSUSE and Arch
Linux. One key signs them. Your package manager installs the
dependencies, and finds new versions with your other updates.

| Package | Contents |
| --- | --- |
| `dpbx` | [D-PBX](https://d-modem.github.io/pbx/), the PBX for modems, dial-up providers and bulletin boards |

The packages are for x86_64, x86, aarch64 and armv7. For Alpine Linux,
see [Alpine packages](packages.md).

## Debian and Ubuntu

    sudo install -d /etc/apt/keyrings
    sudo curl -fsSL -o /etc/apt/keyrings/d-modem.asc \
      https://d-modem.github.io/linux/keys/d-modem-packages.asc
    echo "deb [signed-by=/etc/apt/keyrings/d-modem.asc] https://d-modem.github.io/linux/deb stable main" |
      sudo tee /etc/apt/sources.list.d/d-modem.list
    sudo apt update
    sudo apt install dpbx

## Fedora, RHEL, AlmaLinux and Rocky Linux

    sudo curl -fsSL -o /etc/yum.repos.d/d-modem.repo \
      https://d-modem.github.io/linux/rpm/d-modem.repo
    sudo dnf install dpbx

dnf asks you to accept the key at the first install. On RHEL,
AlmaLinux and Rocky Linux, first turn on EPEL and RPM Fusion for
ffmpeg, Flite and SoX
([D-PBX Linux packages](https://d-modem.github.io/pbx/linux-packages/)).

## openSUSE

    sudo zypper addrepo https://d-modem.github.io/linux/rpm/d-modem.repo
    sudo zypper refresh
    sudo zypper install dpbx

zypper asks you to trust the key at the first refresh.

## Arch Linux

    curl -fsSL -o /tmp/d-modem.asc https://d-modem.github.io/linux/keys/d-modem-packages.asc
    sudo pacman-key --add /tmp/d-modem.asc
    sudo pacman-key --lsign-key 78D0D2086C400F65FE38B22D820CEEA4F1EEE839
    printf '\n[d-modem]\nServer = https://d-modem.github.io/linux/arch/$arch\n' |
      sudo tee -a /etc/pacman.conf
    sudo pacman -Syu dpbx

## Signing key

| Item | Value |
| --- | --- |
| Key | <https://d-modem.github.io/linux/keys/d-modem-packages.asc> (`tools/d-modem-packages.asc`) |
| Fingerprint | `78D0 D208 6C40 0F65 FE38  B22D 820C EEA4 F1EE E839` |
| Type | RSA 4096 |
| Expires | 2031-12-25 |

The key signs the apt index (`InRelease`), the rpm packages and their
index (`repomd.xml`), and the pacman packages and database. The private
key and its passphrase are the `PKG_GPG_PRIVATE_KEY` and
`PKG_GPG_PASSPHRASE` secrets of the D-Modem organization.

## How it is made

Each project builds and tests its deb, rpm and Arch Linux packages when
its `main` branch changes. It publishes them in `linux/` of the
`gh-pages` branch of its repository. Then
`.github/workflows/linux.yml` of this repository collects the packages
of all the projects and makes the repositories
(`tools/linux-merge.sh`):

| Folder | Package manager | Contents |
| --- | --- | --- |
| `linux/deb/` | apt | One suite, `stable`, for all Debian and Ubuntu releases. The programs are static, so one build works on all releases. |
| `linux/rpm/<basearch>/` | dnf, zypper | `x86_64`, `i386`, `aarch64` and `armhfp`, and `d-modem.repo` |
| `linux/arch/<arch>/` | pacman | `x86_64`, `i686`, `aarch64` and `armv7h` |

The repositories keep only the newest build of each package, because
GitHub Pages limits the size of the site. Before the workflow publishes
the repositories, it installs `dpbx` from them in Debian, Fedora,
openSUSE and Arch Linux containers with all signature checks on
(`tools/linux-repo-test.sh`). The result goes to the `linux` branch, and
the site deploys again. The workflow also runs every 30 minutes, in case
a start did not arrive.
