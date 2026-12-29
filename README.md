# Windows Setup 🪟

Personal infrastructure-as-code toolkit for reproducible Windows 11 installs.

It is designed to restore a machine to your preferred state quickly: install apps, import personal configs, and keep sensitive backups private.

## Goals

- Keep the setup idempotent whenever practical.
- Prefer official Microsoft tooling such as PowerShell, Winget, and supported APIs.
- Keep the repository modular and easy to maintain.
- Avoid registry hacks unless there is no supported alternative.

## What this setup restores

- Apps via Winget package list (and removal of deprecated ones via `apps/winget-remove.txt`).
- PowerToys configuration.
- Windows UI preferences (mouse and theme settings).
- Environment variables.
- Startup apps (Run entries and Startup folder).
- Personal private repositories cloned into your user profile (`repos/personal-repos.txt`), created on first
  run and kept up to date with a fast-forward pull.
- Terminal setup (Windows Terminal, PowerShell profiles, Oh My Posh, fastfetch).
- Wisp (launcher + dock that replaces the taskbar) configuration. Manual install, `config.toml` is versioned privately.
  Custom launcher shortcuts: `change-monitor` (`Change-Monitor.cmd`, primary monitor toggle) and `hub-restart`
  (`Hub-Restart.cmd`, retry the phone USB connection). They are Start Menu `.lnk` files pointing to repo-root
  `.cmd` scripts, so they must be recreated on another machine (see `configs/wisp/README.md`).
- PhoneBox (phone panel for the PC) settings: pages, widgets and integrations. Manual install, `config.json` is versioned
  privately because it holds integration keys. `scripts/Refresh-PhoneBoxUsb.ps1` retries the phone's USB connection
  (log in `%LOCALAPPDATA%\PhoneBox\usb-refresh.log`); the logon scheduled task is opt-in
  (`scripts/Install-PhoneBoxUsbTask.ps1`) and is currently not registered. Includes the Discord integration
  (`discord` / `discord-bar` widgets for mute/deafen; needs your own Discord application — see `configs/phonebox/README.md`)
  and a set of `test-*` pages kept until the final panel is picked (`docs/phonebox-widgets.md`).
- LibreHardwareMonitor (installed from Winget, portable): its settings file (`LibreHardwareMonitor.config`, next to
  the exe) is exported to `private-configs/lhm` by `scripts/Export-Lhm.ps1` and restored by `configs/lhm/import.ps1`.
  It is what feeds CPU temperature and power to PhoneBox (Remote Web Server on port 8085, run elevated) — see
  `configs/lhm/README.md`.
- Network adapter stability (Realtek Gaming 2.5GbE): Green Ethernet, EEE and interrupt moderation off, plus the
  adapter's power saving disabled. The only stage that needs an elevated session.
- Wallpaper rotation by time band: the `Wallpaper rotation` scheduled task (at logon + every 2 hours) picks a random
  image from `%USERPROFILE%\Juanma-Images\Images\Wallpapers` — `Light Mode` from 09:00 to 19:00, `Dark Mode` the rest.
  It runs headless (`conhost.exe --headless`, no console window) and is registered by the Finalize stage
  (`scripts/Install-WallpaperTask.ps1` / `scripts/Set-Wallpaper.ps1`).

## Repository layout

- apps/: application manifests and Winget package lists
- apps/winget-apps.txt: packages to install
- apps/winget-remove.txt: deprecated packages to uninstall (cleanup stage)
- repos/: personal private repositories to clone on a fresh machine (URLs only, never credentials)
- configs/: application configuration backups and import hooks
- registry/: grouped registry files for exceptional changes
- scripts/: focused PowerShell scripts for setup stages
- modules/: reusable PowerShell helper functions
- docs/: documentation for maintenance and decisions
- backups/: exported settings that are not ideal for version control

## Quick start ⚡

1. Install Git for Windows.
2. Clone this repository.
3. Open PowerShell in the repository root.
4. Run the interactive menu:

   ```powershell
   .\scripts\Menu.ps1
   ```

Alternative launcher:

```powershell
.\Menu.cmd
```

Recommended order on a fresh machine:

1. Install Winget.
2. Run full setup (installs apps, removes deprecated ones, clones your personal repos, imports configs).
3. Import environment variables.
4. Import config backups.
5. After a few days, run "Update all apps" from the menu to catch updates.

Stages that touch `HKLM`/`ProgramData` need an elevated session; the menu offers to relaunch itself as administrator when needed.

## Removing deprecated apps

`apps/winget-remove.txt` lists packages that must NOT be present. For each one the cleanup stage:

1. stops the app's running processes (most uninstallers otherwise show a "close the app" dialog),
2. tries `winget uninstall --silent --disable-interactivity`,
3. falls back to the vendor uninstaller with its own silent switch (MSI `msiexec /qn`, NSIS `/S`, Inno `/VERYSILENT`, Squirrel `--uninstall`, Firefox-family `helper.exe -ms`),
4. reports anything that still needs manual removal.

The list format is `PackageId | DisplayNamePattern (optional) | ExtraSilentArgs (optional)`.

## Notes

The implementation is modular by design. Each script has a focused responsibility so the setup can grow without becoming brittle.

AI agents contributing to this repo must follow [AGENTS.md](AGENTS.md) — it is the single source of truth for conventions, the repo map, validation commands and the traps we already hit. `.github/copilot-instructions.md` just points there.

Decision notes and things already tried live in [docs/](docs/README.md) — for example [audio and Bluetooth](docs/audio-bluetooth.md).

## Backup policy 🔒

Sensitive or machine-specific data should not be committed by default.

- Keep private exports under private-configs/ (Git-ignored).
- Use public folders only for scripts, templates, and documentation.
- Treat registry exports and app snapshots as private unless intentionally sanitized.

## Config coverage ✅

The current setup flow focuses on environment variables, PowerToys, Windows UI preferences (mouse/theme), startup apps, terminal configuration and Wisp. Each export uses a private backup path so you can rebuild the same machine state without publishing personal data.

Apps without a Winget package are installed from a local manifest (`configs/manual-installs/apps.json`) that reads the installers you keep under `private-configs/manual-installs/` (Git-ignored). Nothing binary is ever committed: the manifest only describes the file to run, the folder to extract into, and which silent switch to use.

## Environment variables safety

Environment variable export/import is hardened for cross-machine portability.

- Windows-managed variables (for example TEMP, TMP, USERPROFILE, APPDATA, LOCALAPPDATA) are skipped by default.
- Paths under user profiles are normalized to portable tokens when possible (for example %USERPROFILE%).
- Unsafe values tied to a different user profile are detected and skipped.
- Import supports preview mode before applying changes.

Preview import without writing changes:

```powershell
.\scripts\Import-EnvironmentVariables.ps1 -DryRun
```

## Typical workflow between desktop and laptop

1. On desktop, run Export everything from the menu.
2. Sync or copy private-configs/ to the target machine securely.
3. On laptop, run the menu and import environment variables and config backups.
4. Restart session if a setting does not apply immediately.

## Disaster recovery (reinstalling the main PC)

`private-configs/` is intentionally Git-ignored, so it never leaves this machine on its own.

To rebuild the main PC from zero:

1. Before wiping, copy the whole `private-configs/` folder somewhere off-machine (external drive, cloud, or another PC via LocalSend).
2. Install Windows, then Git for Windows.
3. `git clone https://github.com/JuanmaPilon/Juanma-Win-Setup.git`
4. Copy the saved `private-configs/` folder back into the repo root.
5. Run `Menu.cmd`: install Winget, run full setup, import environment variables (DryRun first), then import config backups.
6. Sign out/in and open a new terminal to apply shell and UI settings.

What is NOT covered by that folder: the installers themselves — ALSEYE BEM, Archon, NVIDIA driver, Canon, Wisp and MultiMonitorTool have to be downloaded once into `private-configs/manual-installs/`, and then the _manual apps_ stage installs them. Game installs are managed by their launchers, and the Firefox profile module is still pending.
