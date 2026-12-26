# Alpine packages

The D-Modem apk repository has the Alpine packages of the suite in one
place. The D-PBX distribution uses it. You can also add it to a
standard Alpine system. For other distributions, see
[Linux packages](linux.md).

| Package | Contents |
| --- | --- |
| `dpbx`, `dpbx-openrc` | [D-PBX](https://d-modem.github.io/pbx/), the PBX for modems, dial-up providers and bulletin boards |
| `dmodem-login`, `dmodem-login-openrc` | [dmodem-login](https://d-modem.github.io/login/), the login and menu of the dial-up lines |
| `dmodem-bbs`, `dmodem-bbs-openrc` | The [D-Modem BBS](https://d-modem.github.io/bbs/) |
| `dahdi-linux`, `dahdi-linux-lts`, `dahdi-linux-virt`, `dahdi-tools`, `libtonezone` | The [DAHDI drivers and tools](https://d-modem.github.io/dahdi-alpine/) for telephony cards |
| `d-modem-keys` | The public signing key in `/etc/apk/keys` |

The packages are for x86_64, x86, aarch64 and armv7, on each Alpine
branch that is not at end of life, and on edge.

## Install

1. Get the public signing key. Put it in `/etc/apk/keys`:

        wget -O /etc/apk/keys/d-modem-alpine.pub \
          https://d-modem.github.io/apk/keys/d-modem-alpine.pub

2. Add the repository of your Alpine branch. Use `edge` on Alpine edge:

        echo "https://d-modem.github.io/apk/v$(cut -d. -f1,2 /etc/alpine-release)/d-modem" \
          >> /etc/apk/repositories

3. Install the packages:

        apk update
        apk add dpbx dmodem-login dmodem-bbs

## How it is made

Each project builds, tests and signs its own packages when its `main`
branch changes. It publishes them in the `gh-pages` branch of its
repository. Then it starts `.github/workflows/apk.yml` of this
repository, which collects the packages of all the projects
(`tools/apk-merge.sh`). It makes one index for each Alpine branch and
architecture, and signs it with the same key. It keeps the newest 3
builds of each package, so you can go back to an older build with
`apk add <package>=<version>`. Then the site deploys
again. The workflow also runs every 30 minutes, in case a start did not
arrive.

The repository of each project stays available too, for example
`https://d-modem.github.io/login/<branch>/login/`.
