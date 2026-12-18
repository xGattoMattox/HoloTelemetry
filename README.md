# HoloTelemetry — holographic telemetry overlay for Star Citizen

**HoloTelemetry** shows the live telemetry of *Star Citizen* — your character's vital signs, the ship you are flying, its shields, power, weapons, flight assists, landing aids, quantum travel and more — as **holographic MFD widgets** on top of the game. It is the companion of [HoloInput](https://github.com/xGattoMattox/HoloInput): same look, same skins, same way of arranging widgets, but instead of your controllers it shows what the game reports.

*Italiano: [README.it.md](README.it.md)* · *What's new: [CHANGELOG.md](CHANGELOG.md)*

> **This is an unofficial Star Citizen fansite, not affiliated with the Cloud Imperium group of companies. All content on this site not authored by its host or users are property of their respective owners.**
>
> Official Star Citizen website: [robertsspaceindustries.com](https://robertsspaceindustries.com)

---

## Status of the game telemetry

HoloTelemetry reads the **official local telemetry service** that Star Citizen publishes from version **5.0** (gRPC on `127.0.0.1`). Whether that service is active depends on the build Cloud Imperium releases: in some PTU builds it is switched off on the game side, and then HoloTelemetry simply waits (*WAITING FOR TELEMETRY DATA*). Live 4.x builds are not supported.

While the telemetry is not available you can still try every widget with simulated data: start the program with the `TestApp` option (see *Command-line options*).

## Features

- **14 widgets**, each drawn as a cockpit multi-function display (MFD):

  | Widget | What it shows |
  |---|---|
  | Vital signs | Health, oxygen, hunger and thirst as segmented columns, body temperature, gravity, ECG trace with heart rate, CrimeStat shield (0–5). The screen flashes in the colour of a value when it drops to 50%, 20% and 10% |
  | Flight instruments | HUD with speed and altitude tapes, vertical speed, G-meter, heading, hydrogen, quantum fuel and boost reserve, gear / boost / landed lamps |
  | Ship status | Shield faces around the outline of your ship or vehicle (see *Ship outlines*), hull, name and manufacturer |
  | Power | Power plant and powered systems |
  | Ship annunciators | Warning and alarm lamps of the ship panel, master caution |
  | Weapons | Preset, weapons ready, decoys and noise |
  | Flight assists | IFCS switches (coupled, ESP, G-safe, cruise, …), master mode, quantum drive, light amplification |
  | Landing | Landing gear, VTOL, radar altitude, vertical speed |
  | Environment | Radiation dosimeter, breathable air, external temperature, pressure, gravity, intoxication, location, jurisdiction and armistice zone |
  | Diagnostics | Vehicle type, hull, doors, lights, master mode, operator mode, fault summary |
  | Event log | Spawn, death, downed, respawn, boarding, contract and objective events, armistice zone and CrimeStat changes, aUEC balance (can be hidden for streaming) |
  | Quantum travel | Destination, drive state, spool and calibration, time to arrival, distance and trip progress |
  | Contract | Tracked contract, giver, current objective, objectives completed, time left |
  | Performance | Client and server FPS, frame times, ping, packet loss, video memory, lost telemetry packets, FPS graph (needs the `displayinfo` line in `user.cfg`, which the game setup adds — see below) |

- **Single or multiple MFDs**: an MFD shows one widget, or several pages that you change with the buttons on its bottom frame.
- **Square or rectangular MFDs**: a single MFD can be *rectangular*, twice as wide, with two screens side by side that show two widgets at the same time.
- **Widget configurations**: save the list of MFDs and the layout with a name and load it again whenever you want, so you can switch between different setups.
- **Visibility per MFD**: *Always visible* (dimmed with an explanation when there is no data, e.g. *NO SHIP — SIT AT THE CONTROLS TO ACTIVATE*) or *Visible with data*. When the game menu is open the MFDs dim with *GAME MENU*.
- **Four widget styles**: *Panel*, *MFD* (raised metal frame with buttons), *MFD – Milled metal* (bevelled frame with screws) and *MFD – Military armored* (chamfered armoured body, a grip on the side facing the centre of the screen, rivets, hazard stripes and rubber buttons).
- **10 skins** inspired by the *Star Citizen* manufacturers (RSI, Origin, Drake, Anvil, Aegis, MISC, Crusader, ARGO, CNOU, Tumbril), plus an **automatic skin** that takes the colours of the manufacturer of the ship you are seated in.
- **Layouts**: horizontal (bottom or top), vertical (left or right), **Cockpit** (two blocks on the sides of the screen, the default) or **custom**: unlock the layout and drag and resize the MFDs freely, with green alignment guides and magnetic edges, as in HoloInput. Resizing an MFD scales everything inside it.
- **Click-through overlay**: when locked, the overlay never takes the focus from the game and leaves the taskbar: only an icon stays in the notification area, and a double-click on it unlocks the layout.
- **First-start setup of the game**: HoloTelemetry finds Star Citizen on your drives and offers to add to `user.cfg` the lines that turn the telemetry on (see below).
- **Localization**: Italian and English are included; every text can be translated with a simple `.ini` file.
- **Automatic updates**, as in HoloInput: at startup HoloTelemetry checks the official releases on GitHub; when a new version is out it asks you, downloads it with a progress bar, verifies its SHA-256 and restarts updated.
- **Legal notice and Info page**, as in HoloInput: at the first start you read and accept the legal notice (choosing language and skin); *Setup → Info* shows the author's Citizen Dossier, the software information and the unofficial fan project notice.

## Requirements

- Windows 10 or 11, 64-bit.
- *Star Citizen* 5.0 or later, with the telemetry service available in that build.
- The game must run in **borderless window** mode. No overlay can be drawn over a game in exclusive fullscreen.

## Installation

1. Download the latest zip from the [Releases](https://github.com/xGattoMattox/HoloTelemetry/releases) page.
2. Extract it to a folder **where you have write permission**, such as `Documents\HoloTelemetry`. Avoid `Program Files`: HoloTelemetry saves its settings in `HoloTelemetry.ini` next to the executable.
3. Run `HoloTelemetry.exe`. On the first launch you accept the legal notice and choose language and skin; then HoloTelemetry looks for the game (see below).

Nothing is installed in the system and there is no registry entry. To uninstall, delete the folder (and, if you want, the lines added to the game's `user.cfg`).

### Windows security warnings

`HoloTelemetry.exe` is **not digitally signed** (code-signing certificates are expensive for a free hobby project), so Windows may warn you the first time you run it:

- **SmartScreen** ("Windows protected your PC"): click **More info → Run anyway**.
- **Smart App Control** (Windows 11) may block unsigned apps with no "Run anyway" option. To use HoloTelemetry you have to turn it off in *Windows Security → App & browser control → Smart App Control*. Read Microsoft's notes before you do.

**Verify your download:** every release has a `.sha256` file next to the zip, with its **SHA-256**. Check it with `certutil -hashfile HoloTelemetry-v<version>-win64.zip SHA256` (or `Get-FileHash` in PowerShell): the value must match. If you prefer, build the exe yourself from the source code (see *Building from source*).

### Updates

At startup HoloTelemetry checks whether a newer version has been published on the [Releases](https://github.com/xGattoMattox/HoloTelemetry/releases) page. If there is one, it asks you first, showing **what's new** (the matching sections of `CHANGELOG.md`): choose **Update** to download it (with a progress bar), or **Later**. The download is checked against the release's SHA-256 file; then HoloTelemetry replaces its executable and restarts on the new version. Your settings (`HoloTelemetry.ini`), your widget configurations (`Configurazioni` folder) and your `sagome.txt` are kept.

- *Setup → Info* has a **Check for updates** button and a **Check at startup** box to turn the automatic check off (key `ControllaAggiornamenti` in `[Generale]`, on by default).
- The check never interrupts you while the Setup or the game setup window is open: it asks again at the next start.
- The folder must be writable (another reason to avoid `Program Files`). If the update fails, HoloTelemetry offers to open the release page so you can download it manually.
- Only files published on this repository's releases are downloaded: addresses must start with `https://github.com/xGattoMattox/HoloTelemetry/releases/download/`. A release without the `.sha256` file, a zip over 200 MB or a checksum file over 64 KB cancels the update.

## Enabling the game telemetry

The telemetry is turned on by four lines in the `user.cfg` file of the game channel you play (for example `...\StarCitizen\LIVE\user.cfg` or `...\StarCitizen\PTU\user.cfg`):

```
grpc.client.server.enabled = 1
grpc.client.server.port = 2942
server.game.telemetry.enabled = 1
server.game.telemetry.debug.displayinfo = 1
```

The last line adds the performance and network statistics (FPS, frame and thread times, video memory, ping, packet loss, server performance), refreshed once a second: without it the **Performance** MFD stays empty. In the game it is also the debug-info option of the *Game telemetry* options.

At the first start (or with the **Game** button of the command bar) HoloTelemetry looks for Star Citizen in the usual locations of every fixed drive, shows the version of each channel it finds and asks before adding the lines that are missing. When a new version of HoloTelemetry needs more lines, it offers this check once more at the next start. It never changes anything else in the file, it saves a copy first (`user.cfg.holotelemetry.bak`, created once) and it never adds `grpc.client.server.external`: the server stays reachable only from your own PC. If the game is running when the lines are added, restart it.

If Windows does not allow writing in the game folder (for example under `Program Files`), HoloTelemetry asks whether you want to give your user permission to change **only `user.cfg`**: Windows then asks for administrator confirmation. HoloTelemetry itself is never run as administrator.

### Telemetry passphrase

The game can protect the telemetry with a passphrase. In the game open *Options* and find *Game telemetry passphrase*: select it to copy it, then in HoloTelemetry go to *Setup → Telemetry* and press **Paste**. If you press *Regenerate* in the game, copy it again. If the passphrase is missing or wrong the command bar says so.

## Using HoloTelemetry

- **Command bar** (bottom centre of the chosen display): *Setup*, *Game* (telemetry setup of the game), *Lock / Unlock layout*, *Exit*, and the connection status (*TELEMETRY ACTIVE · n PKT/S*, *WAITING FOR TELEMETRY DATA*, *WRONG PASSPHRASE*, …).
- **Lock / unlock**: *Lock layout* on the command bar locks it: the bar disappears and HoloTelemetry leaves the taskbar (and Alt+Tab) and shrinks to an **icon in the notification area** (next to the clock), whose tooltip shows the telemetry status; **double-click the icon** to unlock. **Ctrl+Alt+F8** (global hotkey) works both ways. Unlocked, you can drag and resize the MFDs; dragging one switches the layout to *Custom*. Widgets that touch move together; hold **Ctrl** while dragging to detach one.
- **Setup**:
  - *General*: skin and automatic skin, opacity, layout, margin, spacing, display, always on top, start locked, animations, aUEC balance, widget style, language.
  - *Widgets*: the list of MFDs — single or multiple, format of a single MFD (square or rectangular, with the left and right widget), the widget or pages of each, visibility, width and height (0 = automatic), order. Under *Widget configurations* you can **save** the current list with a name (a `.ini` file in the `Configurazioni` folder next to the exe, with the MFDs, their settings, their screen positions and the layout), **load** a saved one or **clear** the list; Load and Clear are applied with *Save*.
  - *Telemetry*: port (default 2942), passphrase, game folder (empty = automatic search).
  - *Info*: author, version, license, unofficial fan project notice, links to the project page and to the official Star Citizen website, **Check for updates** button and **Check at startup** box.
  - *Default* restores look, arrangement and the default list of MFDs; the game settings are kept.

## Command-line options

| Option | Effect |
|---|---|
| `HoloTelemetry.exe -o TestApp` | Simulated data, without the game: a 60-second cycle seated in a ship (ships change every few seconds, quantum travel, landing) and on foot (armistice zone, game menu open, events). |
| `HoloTelemetry.exe -o FirstBoot` | Runs the first-start procedure again even if `HoloTelemetry.ini` exists. |

## Settings files

- `HoloTelemetry.ini` (next to the exe): every setting and the list of MFDs. It is written when you save the Setup, lock the layout or exit.
- `Configurazioni\<name>.ini` (next to the exe): the widget configurations saved in *Setup → Widgets*.
- `HoloTelemetry.campi.ini` (optional): overrides the field numbers of the telemetry messages, section `[Campi]`, one line per field (for example `InSpeed=1`), in case a future game build renumbers them. Not needed normally.
- `LANG\<language>.ini` (optional): a translation that takes precedence over the built-in one.

## Ship outlines (`sagome.txt`)

### What it is for

The **Ship status** widget draws the shield faces around the top-view outline of the ship or vehicle you are seated in, coloured by the hull level; the **Diagnostics** widget shows the same outline in its top-right corner. The telemetry only tells HoloTelemetry the *class name* of the vehicle (for example `AEGS_Avenger_Titan`): the shapes themselves come from an optional file, `sagome.txt` (*sagome* is Italian for "outlines"), placed **next to `HoloTelemetry.exe`**.

The file is derived from the game's own data, so it is **not distributed** with HoloTelemetry (neither in this repository nor in the releases). Without it the Ship status widget uses a generic ship outline, Diagnostics shows no outline, and everything else works the same. If you create your own file, keep it for personal use: the shapes are Star Citizen content.

### Format

A plain ASCII `.ini` file, read once at the first use (restart HoloTelemetry after changing it). Lines starting with `;` are comments.

- **`[Classi]`** (*classes*): one line per vehicle class, `class name = outline name`. Many classes can share one outline (variants, AI and event versions of the same hull). Class names are compared ignoring upper and lower case.
- **One section per outline**, named as in `[Classi]`, with:
  - `Larghezza` (*width*) and `Lunghezza` (*length*): the real size in metres, used for the proportions of the drawing;
  - `Punti` (*points*): the vertices of the outline, in order, as `x,y` pairs separated by spaces, with a dot as decimal separator. Coordinates are normalized from 0 to 1 inside the width × length rectangle; `y = 0` is the **nose** and `y = 1` the tail. At least three points are needed.

Outlines without size or with fewer than three points are ignored, and so are classes that point to a missing outline.

```ini
; example with an invented vehicle (a simple arrow-shaped hull)
[Classi]
XMPL_Arrow=xmpl_arrow
XMPL_Arrow_Racer=xmpl_arrow

[xmpl_arrow]
Larghezza=12
Lunghezza=20
Punti=0.5000,0.0000 0.7000,0.4500 1.0000,0.9000 0.6000,1.0000 0.4000,1.0000 0.0000,0.9000 0.3000,0.4500
```

### How a class is matched

The class name sent by the game is looked up in `[Classi]`: first an exact match; otherwise the **longest** class the name starts with (names with extra suffixes, e.g. `XMPL_Arrow_Racer_PU_AI` → `XMPL_Arrow_Racer`); otherwise the **shortest** class that starts with the name (shortened names). If nothing matches, the generic outline is used.

## Translating

The texts are in `LANG\italiano.ini` and `LANG\english.ini` (UTF-8, `key=text`). To add a language, copy a file, translate the texts and give it a new name (for example `LANG\deutsch.ini`): it appears in *Setup → General → Language*. Keep the `%d` / `%s` placeholders in the same order.

For developers: `python TOOLS/lang_extract.py` regenerates `LANG/italiano.ini` from the texts in the code, and `python TOOLS/lang_extract.py --check LANG/english.ini` lists missing or extra keys in a translation. After changing a built-in language file, rebuild `HoloObj.res` (see below).

## Building from source

- **Embarcadero Delphi 13 (Community Edition is enough)**, FireMonkey, target **Windows 64-bit**.
- Open `HoloTelemetry.dproj`, choose *Release – Windows 64-bit* and build. No third-party packages are needed.
- `HoloObj.res` (the built-in languages) is already in the repository. After changing `LANG\*.ini` rebuild it with `TOOLS\build_res.bat` (needs `brcc32`, from the *RAD Studio Command Prompt*) or with `python TOOLS/build_res.py`.
- Run with `-o TestApp` (*Run → Parameters*) to see the widgets without the game.

### Source code layout

| Path | Contents |
|---|---|
| `HoloTelemetry.dpr` | Program; widgets and skins register themselves in their `initialization` section, so adding a unit here is enough |
| `Holo.Main` | Overlay window, command bar, layouts, first start, Setup |
| `Holo.Setup`, `Holo.Dialog`, `Holo.UI` | Setup window, dialogs, shared UI controls and display helpers |
| `Holo.Config` | Settings, `HoloTelemetry.ini` and widget configurations |
| `Holo.Grpc`, `Holo.Proto`, `Holo.Telemetry` | Hand-written HTTP/2 + gRPC client for `127.0.0.1`, protobuf reader, telemetry model and decoder |
| `Holo.GameSetup` | Search for the game channels and `user.cfg` setup |
| `Holo.Widget` | Widget base class, MFD frame (styles, pages, dimming, alarm flash), drag / resize / magnetic edges |
| `Holo.Ships` | Ship and vehicle outlines by class name, read from the optional `sagome.txt` (not distributed) |
| `Holo.Disclaimer`, `Holo.About` | Legal notice of the first start, Info page of the Setup (author, software, fan notice) |
| `Holo.Updater` | Automatic updates from the GitHub releases (check, what's new, download, SHA-256, replacement and restart) |
| `Holo.TestData` | Simulated data for `TestApp` |
| `Holo.Lang`, `LANG\`, `HoloObj.rc` | Localization and built-in languages |
| `Holo.Skins`, `SKINS\` | Colour skins |
| `PILOTA\` | Character widgets: vital signs, environment, event log, contract, performance |
| `VOLO\` | Flight widgets: instruments, flight assists, landing, quantum travel |
| `NAVE\` | Ship widgets: status, power, annunciators, weapons, diagnostics |
| `TOOLS\` | Language and resource tools |
| `ARTWORK\` | Icon sources |

The code follows the conventions of HoloInput: Italian identifiers and comments, a header before every routine (*Autore, Nome, Parametri, Scopo, Data Ultima Modifica, Funzionamento*), type prefixes in lower case (`s` string, `i` integer, `d` floating point, `b` boolean, `e` enumeration, `r` record, `a` array, `o` object, `m` method pointer), `F` for fields, `A` for parameters and `G` for globals.

## Security

- For the telemetry HoloTelemetry connects **only to `127.0.0.1`** (the telemetry server of the game on your own PC) and sends nothing anywhere.
- The only internet access is the **update check** (it can be turned off): a request to the GitHub API for the latest release of this repository and, if you accept, the download of the zip and of its `.sha256` file, accepted only from `https://github.com/xGattoMattox/HoloTelemetry/releases/download/`, verified with SHA-256 and saved under a fixed temporary name, with size limits.
- It only **reads** what the game publishes through its telemetry service: it does not inject into the game, read its memory or send inputs.
- `user.cfg` is changed only with your consent, only by adding the missing lines, after saving a copy; the server is never opened to the local network.
- Windows libraries are loaded only from the system folder (`Holo.SafeDll`).

## License

HoloTelemetry is free software, released under the **GNU General Public License v3** with additional terms (author attribution, marking of modified versions, names and Star Citizen content): see [LICENSE](LICENSE). The author's avatar (`ARTWORK/avatar.*`) is not covered by the GPL.

Star Citizen®, Squadron 42®, Roberts Space Industries® and Cloud Imperium® are trademarks of Cloud Imperium Rights LLC; the manufacturer, ship and vehicle names and all other Star Citizen content belong to Cloud Imperium Rights LLC and Cloud Imperium Rights Limited.

## Author

**Citizen GattoMatto** — [RSI Citizen Dossier](https://robertsspaceindustries.com/en/citizens/GattoMatto)
