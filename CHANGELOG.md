# Changelog

All notable changes to HoloTelemetry are listed here, newest first.
Versions follow the exe's version info (`Major.Year.Month.Day`).

## [0.2026.12.14] - 2026-12-14

First public release.

### Added

- **Telemetry client.** Reads the local telemetry service of *Star Citizen* 5.0 and later (gRPC on `127.0.0.1`, default port 2942), with optional passphrase, automatic reconnection and a connection status in the command bar. The decoder covers the fields of build 5.0.204: character vital signs, state and environment, location with jurisdiction and armistice zone, tracked contract, CrimeStat, operator mode; vehicle, shields, power, annunciators, flight instruments and assists, landing gear, quantum travel; weapons and countermeasures; game state (menu open) and debug performance; frame sequence numbers, used to count lost telemetry packets.
- **14 MFD widgets**: Vital signs, Flight instruments, Ship status, Power, Ship annunciators, Weapons, Flight assists, Landing, Environment, Diagnostics, Event log, Quantum travel, Contract and Performance.
- **Vital signs alarm.** When health, oxygen, hunger or thirst drops to 50%, 20% or 10% the MFD screen flashes in the colour of that value, every 10 s, 2 s or 0.5 s, until it recovers; with several values in alarm the most important one wins (health, oxygen, hunger, thirst).
- **Derived events** in the Event log: contract tracked, objective completed, entered / left the armistice zone, CrimeStat raised or lowered.
- **Single and multiple MFDs**, with page buttons on the bottom frame, and visibility per MFD (*Always visible* or *Visible with data*). MFDs without data are dimmed with an explanation (*OFFLINE*, *NO SHIP*, *NO DATA*); with the game menu open they show *GAME MENU*.
- **Widget styles**: Panel, MFD, MFD – Milled metal and MFD – Military armored (its grip goes on the side facing the centre of the screen).
- **Skins**: 10 manufacturer skins and the automatic skin of the ship you are seated in.
- **Layouts**: horizontal, vertical, Cockpit (default) and custom, with drag, resize (content scales with the MFD), green alignment guides and magnetic edges. Global hotkey **Ctrl+Alt+F8** to lock and unlock; *Start locked* option.
- **Game setup**: finds the game channels on every fixed drive and adds to `user.cfg` only the missing telemetry lines, with a backup copy and, when needed, a permission limited to `user.cfg` granted through a Windows administrator prompt.
- **Ship outlines**: the Ship status and Diagnostics widgets draw the top-view outline of your ship or vehicle when the optional `sagome.txt` is next to the exe (not distributed, because it is derived from the game's data); otherwise a generic outline.
- **Automatic updates**, as in HoloInput: at startup HoloTelemetry checks the GitHub releases and, with your consent, shows what's new, downloads the zip with a progress bar, verifies it with the release's `.sha256` file, replaces the exe and restarts. *Setup → Info* has the **Check for updates** button and the **Check at startup** box.
- **Legal notice and Info page**, as in HoloInput: the legal notice is shown at the first start (with language and skin choice) until it is accepted, and again when it changes; *Setup → Info* shows the author's Citizen Dossier, the software information, the unofficial fan project notice and links to the project page and to the official Star Citizen website.
- **Simulated data** (`-o TestApp`) to try every widget without the game; `-o FirstBoot` repeats the first-start procedure.
- **Languages**: Italian and English built in, language choice in *Setup → General*, translatable `LANG\*.ini` files; `TOOLS/lang_extract.py` and `TOOLS/build_res.py` / `build_res.bat` for translators and developers.
