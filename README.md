<!-- vim:set fileencoding=utf8 fileformat=unix filetype=gfm tabstop=2 expandtab: -->

# Conky-OSL: A Versatile System Monitor for Your Desktop

Conky is a lightweight system monitor originally based on `torsmo`. Beyond its rich set of built-in variables, it can display almost any system metric on your desktop or in its own window via external scripts and helpers.

**Conky-OSL** provides a ready-to-run configuration (`conky-osl.conf`) and an automated host setup script (`setup_conky.sh`) tailored for **dark desktop backgrounds** across single- and dual-monitor setups.

> [!TIP]
> If you find this configuration useful, a ⭐ on GitHub helps a lot!

---

## Highlights & Supported Environments

`conky-osl.conf` was originally developed for **openSUSE** (Leap 15.x / 16.x, Tumbleweed, Slowroll) and **SLES** under GNOME and KDE, and runs reliably on **Debian**, **Ubuntu**, and **ZorinOS** as well. Written and maintained by Ralph Roth, ROSE SWE (<http://rose-swe.bplaced.net/>), subject to his copyright.

* **Dark-theme optimized:** High-contrast typography and graphs designed for dark wallpapers and GNOME extensions (such as *Dash to Panel*).
* **Automatic host adaptation (`setup_conky.sh`):**
  * **Network interface:** Detects the active default-route interface (Ethernet, USB-C/Thunderbolt dock, or Wi-Fi) while ignoring virtual bridges (`docker0`, `virbr0`, `veth*`, VPN tunnels).
  * **CPU temperature:** Automatically maps the local `hwmon` sensor (`coretemp` on Intel, `k10temp`/`zenpower` on AMD, or `thinkpad`/`acpitz` fallbacks).
  * **Universal GPU load (`AMD` / `NVIDIA` / `Intel`):** Installs `~/.config/conky/gpu_usage.sh` with 1-second tmpfs caching and hybrid-laptop power-saving awareness (avoids waking suspended discrete GPUs).

---

## Requirements

### Core Dependencies

| Package / Tool | Purpose | Notes |
| :--- | :--- | :--- |
| `conky` | Main monitor binary | X11 / Xwayland support enabled (`out_to_x = true`) |
| `gawk` | Text processing for network & GPU output | **GNU Awk 4.x or 5.x required** (`mawk` is not compatible) |
| `lsof` | Displays active `ESTABLISHED` TCP connections | Installed by default on most distributions |
| `iproute2` | Interface and default-route detection (`ip`) | Used by `setup_conky.sh` |
| `wget`, `sed` | Public IP lookup and template rendering | Standard base utilities |
| `DejaVu Sans Mono` | Configured default monospace font | Package usually named `dejavu-fonts` or `fonts-dejavu-core` |

### Optional / Hardware-Specific Packages

| Hardware / Feature | Package / Interface | Notes |
| :--- | :--- | :--- |
| **AMD GPUs** (`amdgpu`) | *None (built into Linux kernel)* | Reads `gpu_busy_percent` directly from `sysfs` |
| **NVIDIA GPUs** (`nvidia`) | `nvidia-utils` / `nvidia-smi` | Queries `nvidia-smi` only when the dGPU is awake |
| **Intel GPUs** (`i915` / `xe`) | `igt-gpu-tools` (openSUSE) / `intel-gpu-tools` (Debian/Ubuntu) | Optional: uses `intel_gpu_top` if granted `cap_perfmon`; otherwise falls back automatically to `sysfs` GPU clock scaling |
| **Extra hardware sensors** | `sensors` / `lm-sensors` | Useful for inspecting additional board sensors |

> [!NOTE]
> For exact 3D engine load on **Intel GPUs** without running as `root`, grant `cap_perfmon` once after installing `intel_gpu_top`:
> ```bash
> sudo setcap cap_perfmon+ep "$(command -v intel_gpu_top)"
> ```

---

## Setup & Installation

### Automatic Setup (Recommended)

Run `setup_conky.sh` inside the repository folder. It generates `conky-osl-fixedlan.conf`, installs `~/.config/conky/gpu_usage.sh`, and copies the adapted configuration to `~/.config/conky/conky.conf`:

```bash
chmod +x setup_conky.sh
./setup_conky.sh
```

Example run:

```console
$ ./setup_conky.sh
./setup_conky.sh: Using network interface [enp198s0f3u1u2]
./setup_conky.sh: Using CPU temperature sensor [hwmon k10temp temp 1]
./setup_conky.sh: Installed /home/ralph/.config/conky/gpu_usage.sh (detected DRM drivers: amdgpu )
./setup_conky.sh: Updated /home/ralph/.config/conky/conky.conf
```

### Manual Installation (Fallback)

> [!IMPORTANT]
> `conky-osl.conf` ships with `eth0` and `hwmon coretemp temp 1` hardcoded as template placeholders. If you copy the file manually instead of running `./setup_conky.sh`, adjust those values and ensure `~/.config/conky/gpu_usage.sh` exists.

```bash
# Modern Conky path (openSUSE Leap 15.5+, 16.x, Tumbleweed, Debian/Ubuntu)
mkdir -p ~/.config/conky
cp conky-osl.conf ~/.config/conky/conky.conf

# Legacy path (older Conky releases)
cp conky-osl.conf ~/.conkyrc
```

---

## Running Conky

Verify that `DejaVu Sans Mono` is available on your system:

```console
$ fc-match "DejaVu Sans Mono"
DejaVuSansMono.ttf: "DejaVu Sans Mono" "Book"
```

Start Conky manually:

```bash
conky --daemonize
# Or legacy style with explicit config path:
nohup conky -c ~/.config/conky/conky.conf >/dev/null 2>&1 &
```

### GNOME / Wayland Autostart

Under GNOME, you can register Conky via **GNOME Tweaks → Startup Applications**, or create `~/.config/autostart/conky.desktop`:

```ini
[Desktop Entry]
Type=Application
Name=conky
Comment=Conky-OSL System Monitor
# Delay avoids Xwayland race conditions on GNOME/Wayland logins
Exec=sh -c 'sleep 15 && conky --daemonize --pause=1'
StartupNotify=false
Terminal=false
Icon=conky-logomark-violet
Categories=System;Monitor;
```

> [!TIP]
> **Laptops with USB-C / Thunderbolt Docks:** If you frequently switch between docked Ethernet and Wi-Fi, run `setup_conky.sh` right before launching Conky in `Exec=` so the active network interface updates automatically at login:
> ```ini
> Exec=sh -c 'sleep 15 && /path/to/conky-osl/setup_conky.sh && conky --daemonize --pause=1'
> ```

---

## Example Screenshots

![GNOME / ZorinOS Desktop Example (Dark Background)](https://raw.githubusercontent.com/roseswe/conky-osl/master/ExampleZorinOS172.jpg "GNOME/ZorinOS Desktop Example (Dark Background)")
![openSUSE Leap 15.5 GNOME Desktop Example (Blue Background)](https://raw.githubusercontent.com/roseswe/conky-osl/master/ExampleOS155.png "GNOME 15.5 Desktop Example (Blue Background)")

---

## Tested Conky Versions

| Distribution | Status | Tested Package Versions |
| :--- | :---: | :--- |
| **openSUSE Leap 16.0 / 16.1** | ✅ | `conky-1.13.1-bp160.1.3.x86_64`, openSUSE 16.1 |
| **openSUSE Tumbleweed** | ✅ | `1.13.1-3.2` (06/2023), `1.21.7-1.2` (02/2025), `1.22.2-1.1` (08/2025) |
| **openSUSE Slowroll** | ✅ | `1.21.7-1.2`, `1.22.2-1.1`, `1.24.0-1699.8.pm.3`, `1.24.2-1699.8.pm.1` |
| **openSUSE Leap 15.6** | ✅ / ⚠️ | ✅ `1.13.1-150600.11.pm.8` · ⚠️ `1.11.5-1.20` · ❌ `1.21.7` / `1.22.2` Packman (slow startup) |
| **openSUSE Leap 15.1 – 15.4 & SLES 15.3** | ✅ | `1.11.5-1.20`, `1.11.6-pm151.*`, `1.13.1-150400.*` (Packman) |
| **Debian 12 (12.0 – 12.11, LXDE)** | ✅ | `conky-1.18.3` (`i686`) |
| **ZorinOS 17.1 – 17.3** | ✅ | `conky-1.12.2-1` |
| **ZorinOS 18.0 – 18.2** | ✅ | `conky 1.12.2-1`, `conky-all 1.19.6-1build3` (`noble`) |
| **Pop!_OS 24.04 LTS** | ⚠️ | `conky-1.19.6` (renders in a visible window that must be positioned manually) |

<details>
<summary>Commands to check your installed Conky package</summary>

```bash
# openSUSE / SLES (RPM)
rpm -q conky

# Debian / Ubuntu / ZorinOS / Pop!_OS (DPKG)
dpkg -l 'conky*' | grep ^ii
```

</details>

---

## Color Customization (Dark Backgrounds)

<details>
<summary><strong>Graph Color Gradients (<code>cpugraph</code> / <code>diskiograph</code> / <code>execigraph</code>)</strong></summary>

### Subtle & Balanced Gradients

| Conky Snippet | Start | End | Palette |
| :--- | :--- | :--- | :--- |
| `${cpugraph 40,320 2F4F4F 98FB98 s -t -l}` | `#2F4F4F` | `#98FB98` | Dark Slate Gray → Pale Green |
| `${cpugraph 40,320 2F4F4F 4682B4 s -t -l}` | `#2F4F4F` | `#4682B4` | Dark Slate Gray → Steel Blue |
| `${cpugraph 40,320 FFD700 FFA07A s -t -l}` | `#FFD700` | `#FFA07A` | Gold → Light Salmon |
| `${cpugraph 40,320 FF8C00 FFA500 s -t -l}` | `#FF8C00` | `#FFA500` | Dark Orange → Orange |
| `${cpugraph 40,320 FFD700 FF4500 s -t -l}` | `#FFD700` | `#FF4500` | Gold → Orange Red |
| `${cpugraph 40,320 4B0082 DA70D6 s -t -l}` | `#4B0082` | `#DA70D6` | Indigo → Orchid |
| `${cpugraph 40,320 008080 00FFFF s -t -l}` | `#008080` | `#00FFFF` | Teal → Cyan |
| `${cpugraph 40,320 8B4513 DEB887 s -t -l}` | `#8B4513` | `#DEB887` | Saddle Brown → Burlywood |
| `${cpugraph 40,320 483D8B B0E0E6 s -t -l}` | `#483D8B` | `#B0E0E6` | Dark Slate Blue → Powder Blue |
| `${cpugraph 40,320 800080 FF00FF s -t -l}` | `#800080` | `#FF00FF` | Purple → Magenta |

### Warm / Light Pastel Gradients

| Conky Snippet | Start | End | Palette |
| :--- | :--- | :--- | :--- |
| `${cpugraph 40,320 FFFFFF FFD700 s -t -l}` | `#FFFFFF` | `#FFD700` | White → Gold |
| `${cpugraph 40,320 FFFACD FFD700 s -t -l}` | `#FFFACD` | `#FFD700` | Lemon Chiffon → Gold |
| `${cpugraph 40,320 FFFFFF FFE4C4 s -t -l}` | `#FFFFFF` | `#FFE4C4` | White → Bisque |
| `${cpugraph 40,320 FFFACD FFFFFF s -t -l}` | `#FFFACD` | `#FFFFFF` | Lemon Chiffon → White |
| `${cpugraph 40,320 FFF8DC FFD700 s -t -l}` | `#FFF8DC` | `#FFD700` | Cornsilk → Gold |
| `${cpugraph 40,320 FFFFF0 FFDAB9 s -t -l}` | `#FFFFF0` | `#FFDAB9` | Ivory → Peach Puff |
| `${cpugraph 40,320 FFFFFF FFEBCD s -t -l}` | `#FFFFFF` | `#FFEBCD` | White → Blanched Almond |
| `${cpugraph 40,320 F0FFF0 FFD700 s -t -l}` | `#F0FFF0` | `#FFD700` | Honeydew → Gold |
| `${cpugraph 40,320 FFFFFF FFF0F5 s -t -l}` | `#FFFFFF` | `#FFF0F5` | White → Lavender Blush |
| `${cpugraph 40,320 FFFACD FFE4E1 s -t -l}` | `#FFFACD` | `#FFE4E1` | Lemon Chiffon → Misty Rose |

### High-Contrast Gradients

| Conky Snippet | Start | End | Palette |
| :--- | :--- | :--- | :--- |
| `${cpugraph 40,320 000000 FFFFFF s -t -l}` | `#000000` | `#FFFFFF` | Black → White |
| `${cpugraph 40,320 000000 FFD700 s -t -l}` | `#000000` | `#FFD700` | Black → Gold |
| `${cpugraph 40,320 000080 00FFFF s -t -l}` | `#000080` | `#00FFFF` | Navy → Cyan |
| `${cpugraph 40,320 8B0000 FF69B4 s -t -l}` | `#8B0000` | `#FF69B4` | Dark Red → Hot Pink |
| `${cpugraph 40,320 006400 7FFF00 s -t -l}` | `#006400` | `#7FFF00` | Dark Green → Chartreuse |
| `${cpugraph 40,320 4B0082 FF00FF s -t -l}` | `#4B0082` | `#FF00FF` | Indigo → Magenta |
| `${cpugraph 40,320 191970 87CEFA s -t -l}` | `#191970` | `#87CEFA` | Midnight Blue → Light Sky Blue |
| `${cpugraph 40,320 8B4513 FFA500 s -t -l}` | `#8B4513` | `#FFA500` | Saddle Brown → Orange |
| `${cpugraph 40,320 2F4F4F 00FF7F s -t -l}` | `#2F4F4F` | `#00FF7F` | Dark Slate Gray → Spring Green |
| `${cpugraph 40,320 800080 FFFF00 s -t -l}` | `#800080` | `#FFFF00` | Purple → Yellow |

</details>

<details>
<summary><strong>Recommended <code>default_color</code> Values for Dark Themes</strong></summary>

| Cool Blue / Gray Tints | Hex | Near-White Tints | Hex |
| :--- | :--- | :--- | :--- |
| Light Blue | `#ADD8E6` | White Smoke | `#F5F5F5` |
| Sky Blue | `#87CEEB` | Ghost White | `#F8F8FF` |
| Pale Cyan | `#AFEEEE` | Snow | `#FFFAFA` |
| Powder Blue | `#B0E0E6` | Ivory | `#FFFFF0` |
| Steel Blue | `#4682B4` | Floral White | `#FFFAF0` |
| Slate Gray | `#708090` | Alice Blue | `#F0F8FF` |
| Cornflower Blue | `#6495ED` | Lavender | `#E6E6FA` |
| Cadet Blue | `#5F9EA0` | Azure | `#F0FFFF` |
| Light Steel Blue | `#B0C4DE` | **Mint Cream** *(current default)* | `#F5FFFA` |
| Medium Turquoise | `#48D1CC` | Honeydew | `#F0FFF0` |

</details>

---

## Known Issues & TODO

- [x] Auto-detect active LAN/Wi-Fi interface while ignoring virtual bridges (`setup_conky.sh`)
- [x] Auto-detect Intel/AMD CPU `hwmon` temperature sensor (`setup_conky.sh`)
- [x] Add multi-vendor GPU utilization bar for AMD, NVIDIA, and Intel (`gpu_usage.sh`)
- [ ] Kernel warning: `conky uses wireless extensions which will stop working for Wi-Fi 7 hardware; use nl80211`
- [ ] Virtual machines typically do not expose CPU `hwmon` temperature sensors
- [ ] `lsof` may not list open TCP/UDP connections when routed through certain network bridges (see issue `#3`)
- [ ] Pop!_OS 24.04 renders Conky inside a movable standard window instead of a desktop dock
- [ ] Evaluate emoji font integration (<https://github.com/googlefonts/noto-emoji/releases>)
- [ ] Migrate deprecated transparency settings in Conky 1.21+ (`own_window_transparent` / `own_window_argb_visual` → `own_window_colour = '#00000000'`) while preserving compatibility with Conky 1.11–1.13 on Leap

<details>
<summary>Conky 1.24+ deprecation warnings reference log</summary>

```text
[2026-08-17 12:58:05.666] [warn ] [src/lua/setting.cc:215] 'own_window_transparent' is deprecated and will be removed in a future release: Use own_window_colour with alpha instead (e.g. '#00000000').
[2026-08-17 12:58:05.668] [info ] [src/output/x11.cc:677] window type - dock
[2026-08-17 12:58:05.669] [info ] [src/output/x11.cc:804] drawing to created window 0x1800002
[2026-08-17 12:58:05.670] [info ] [src/lua/x11-settings.cc:67] drawing to double buffer
[2026-08-17 12:58:05.670] [warn ] [src/lua/setting.cc:74] setting 'own_window_argb_visual' has been removed: ARGB is now always enabled when available. Control opacity with `own_window_colour` (e.g. '#8000').
[2026-08-17 12:58:05.671] [warn ] [src/core.cc:442] invalid CPU number '(null)', falling back to CPU 1
[2026-08-17 12:58:05.691] [info ] [src/conky.cc:1877] 'GNOME' wayland session running
```

</details>

---

## References

* Conky Variables Reference: <http://conky.sourceforge.net/variables.html>
* ArchWiki Conky Tips & Tricks: <https://wiki.archlinux.org/title/Conky/Tips_and_tricks>

<!-- $Id: README.md,v 1.49 2026/12/29 10:40:53 ralph Exp $ -->