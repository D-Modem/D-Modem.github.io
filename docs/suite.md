# How the pieces fit together

The modem core of D-Modem is the centre of the suite. Each other part of
the suite either carries the core to a different location or answers the
calls that it makes.

```
 caller's side                               answering side
 ─────────────                               ──────────────
 terminal, fax, PPP                          Asterisk / FreeSWITCH / FreePBX
        │                                               │
 dmodemd (D-Modem)  ── SIP call ──▶  PBX ──▶  app_dmodem (D-Modem)
   or the app                                           │
   or a pico-serial stick on a phone line          dmodem-login (login)
                                                        │
                                                bbs, PPP, a shell
```

## Calling out

- **On a computer**, `dmodemd` of [D-Modem](https://github.com/D-Modem/D-Modem)
  makes a SIP call and gives the computer a serial port (a pty, a COM
  port or a socket). Terminal programs, fax software and `pppd` dial
  through this port with AT commands, as with a hardware modem.
- **On a desktop**, the [desktop app](https://d-modem.github.io/gui/)
  has the modem built in and shows it in a window, with a terminal, a
  phone and the settings of the modem. It is one Win32 app for Windows,
  macOS, Linux and Haiku.
- **On an old Windows PC**, the [Windows driver](https://d-modem.github.io/windows-driver/)
  gives Windows 95 to XP a usual COM port, with D-Modem behind it.
- **On a phone**, the [D-Modem app](https://github.com/D-Modem/app) runs
  the same core on Android or iOS, with its own terminal, fax and dial-up
  internet.
- **On a real phone line**, a [pico-serial](https://github.com/D-Modem/hardware)
  Line stick is the interface to the line, and D-Modem is the modem
  behind it. The serial adapters connect vintage computers to D-Modem.
  To the computer, D-Modem is the same as a modem on its serial port.

## Answering

- **[D-PBX](https://d-modem.github.io/pbx/)** is a telephone system of
  its own. It answers modem and fax calls with
  [dmodem-go](https://d-modem.github.io/dmodem-go/), the Go version of the
  modem, and starts PPP, the login or the BBS for the caller.
- **The PBX modules of D-Modem** (`app_dmodem` for Asterisk and FreePBX,
  `mod_dmodem` for FreeSWITCH, `dmodem-ari`) answer a modem call on a
  phone number.
- **[dmodem-login](https://github.com/D-Modem/login)** is the first thing
  that the caller sees when the modems connect. It gives a login, the
  message of the day and a menu of the tasks that the caller can do.
- **[bbs](https://github.com/D-Modem/bbs)** is one of those tasks. It is
  a bulletin board that also accepts telnet, SSH and TN3270 callers.
  [go-ibmterm](https://github.com/D-Modem/go-ibmterm) draws its 3270 screens.
- **Other services** for callers:
  [WebOne-go](https://d-modem.github.io/WebOne-go/) lets old web browsers
  open modern websites,
  [retrossl](https://d-modem.github.io/retrossl/) gives old clients SSL and
  TLS, [speaking-clock](https://d-modem.github.io/speaking-clock/) tells
  the time on a call, and [acts-go](https://d-modem.github.io/acts-go/)
  sets clocks through the NIST time service.

## Testing

- **[modem-test-runner](https://d-modem.github.io/modem-test-runner/)**
  tests D-Modem against a physical modem on a different machine.
- **[courier-emu](https://d-modem.github.io/courier-emu/)** and
  **[modem-emu](https://d-modem.github.io/modem-emu/)** run the firmware
  of old modems in software. Thus D-Modem can test against modems that
  are rare or broken.
- **[firmware](https://d-modem.github.io/firmware/)** keeps the firmware
  images of old modems for these tests.

## Licences

Most repositories are under the GNU AGPL 3.0 only, or a commercial
licence from the D-Modem Authors. Some repositories have a different
licence, for example the ports of other projects and the firmware images.
The README of each repository has the details.
