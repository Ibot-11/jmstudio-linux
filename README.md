# jmstudio-linux

Run **JMStudio** (3DMakerpro's Windows 3D scanner software) on Linux using **Proton**.

> Unofficial community helper — not affiliated with 3DMakerpro or JMMeta. JMStudio is proprietary and not included; you download the Windows installer yourself and `jmstudio-linux` sets up the Proton prefix, USB permissions, and Wine camera patches around it.

**Status:** Experimental, tested and working with a **3DMakerpro Moose** (scanner detection, live preview, LED brightness control, scanning & processing). Other 3DMakerpro models are untested and may require additional USB IDs.

## Quick Install

```bash
curl -fsSL https://raw.githubusercontent.com/Ibot-11/jmstudio-linux/main/install.sh | bash
```

Or clone the repository and run `./install.sh`.

The guided installer prompts before each system change and walks through:
1. Checking Steam, **Proton Experimental**, and build tools.
2. Opening the [JMMeta download page](https://forum.jimumeta.com/home/help/download.html) (free account required) and waiting for the installer in `~/Downloads`.
3. Installing JMStudio into a dedicated Proton prefix.
4. Installing USB `udev` rules for the scanner (asks for your password once).
5. Building and installing the Wine camera patches into the prefix.
6. Adding a desktop entry and running `jmstudio-linux doctor`.

Re-run the installer (or `jmstudio-linux install`) anytime to update or repair; pass `--yes` to accept all prompts. Run `jmstudio-linux uninstall` to remove everything.

## Requirements

- **Steam** with **Proton Experimental** installed (other Proton builds work via `--proton`, or system Wine via `--runner wine`).
- A Vulkan-capable GPU with up-to-date Mesa or NVIDIA drivers.
- `bash`, `curl`, `usbutils` (`lsusb`).
- Build tools for the camera patches: `clang`, `lld`, `flex`, `bison`, `gcc`, `make`, `patch`, `tar`, `xz`, and Linux kernel headers (`linux/videodev2.h`).
- A free [JMMeta](https://forum.jimumeta.com/home/help/download.html) account (required to download JMStudio and log in on first launch).

## Manual Setup

Download **JMStudio (Windows)** from <https://forum.jimumeta.com/home/help/download.html>, then run:

```bash
git clone https://github.com/Ibot-11/jmstudio-linux.git
cd jmstudio-linux

./jmstudio-linux setup --silent ~/Downloads/JMStudioSetup-*.exe
./jmstudio-linux udev
./jmstudio-linux camerafix
./jmstudio-linux doctor
./jmstudio-linux run
```

## Commands

| Command | Description |
| --- | --- |
| `install [--yes] [--installer FILE]` | Guided setup, update, or repair |
| `setup [--silent] [INSTALLER.exe]` | Create prefix and run the JMStudio installer |
| `run [args]` | Start JMStudio (default command) |
| `doctor` | Check Proton, USB access, camera fix, GPU, and scanner |
| `udev` | Install [`udev/70-3dmakerpro.rules`](udev/70-3dmakerpro.rules) |
| `camerafix [build\|install\|remove\|status]` | Manage the patched Wine camera DLLs (default: `install`) |
| `logs` | Print the path to the newest Proton log |
| `desktop` / `set-exe PATH` | Recreate desktop entry / override `JMStudio.exe` path |
| `winecfg` / `regedit` / `cmd` / `reg` / `winetricks` | Run Wine tools inside the prefix |
| `uninstall` | Remove desktop entry, launcher link, and optionally USB rules & prefix |

**Options:** `--debug`, `--proton NAME|DIR`, `--runner auto|slr|proton|wine`  
**Environment:** `JMSTUDIO_HOME` (default `~/.local/share/jmstudio-linux`), `JMSTUDIO_PROTON`, `JMSTUDIO_RUNNER`, or export custom variables in `~/.config/jmstudio-linux/env`.

## Camera Fix

Stock Wine cannot expose the scanner's USB device paths, PnP display names, Media Foundation video devices, or DirectShow exposure controls (which drive the Moose's LEDs), and can hang when stopping a camera stream.

`jmstudio-linux camerafix` downloads the SHA-256-verified Wine 11.0 source, applies the patches in [`patches/`](patches/) (`devenum.dll`, `mf.dll`, and the `qcapjm` camera filter), and installs them **only inside the JMStudio prefix** — Proton itself is never modified. Re-run `jmstudio-linux camerafix` after Proton or repo updates.

## Troubleshooting

- **Scanner not detected:** Run `jmstudio-linux doctor` and fix any `FAIL` checks (make sure `udev` and `camerafix` are installed), or try a different USB port.
- **Other 3DMakerpro scanners:** Check `lsusb` for the scanner's USB IDs, add them to [`udev/70-3dmakerpro.rules`](udev/70-3dmakerpro.rules) and `KNOWN_IDS` in [`jmstudio-linux`](jmstudio-linux), then run `jmstudio-linux udev`. Pull requests with new IDs are welcome.
- **Startup crash or hang:** Install the VC++ runtime via `jmstudio-linux winetricks vcrun2022`. If JMStudio hangs on launch, stop it (`pkill -x JMStudio.exe`) and relaunch.
- **HiDPI scaling:** Run `jmstudio-linux winecfg` and adjust DPI under **Graphics**.
- **Logs & bug reports:** Run `jmstudio-linux --debug run` and check `jmstudio-linux logs`. JMStudio's own logs are located in `~/.local/share/jmstudio-linux/prefix/pfx/drive_c/users/steamuser/AppData/Roaming/Jimuyida/JMStudio/log/`.

## License

- Scripts: MIT ([`LICENSE`](LICENSE))
- Wine patches in [`patches/`](patches/): GNU LGPL-2.1-or-later
- JMStudio and all related trademarks belong to their respective owners and are not distributed here.
