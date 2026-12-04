<p align="center">
  <img src="assets/slash-mark.svg" alt="" width="96">
</p>

<h1 align="center">G14 Controls</h1>

<p align="center"><strong>The ASUS ROG Zephyrus G14 control centre, built into the Omarchy bar.</strong></p>

<p align="center">
  <code>Modes &amp; fans</code> · <code>Power limits</code> · <code>GPU / MUX</code> · <code>Aura &amp; Slash</code> · <code>Battery care</code> · <code>Live sensors</code>
</p>

G14 Controls brings what [G-Helper](https://github.com/seerge/g-helper) does on
Windows to Omarchy. It talks to the supported `asusctl` / `asusd` stack. It
never touches the EC directly, and needs root only for one optional fix you
run yourself. Everything it draws comes
from the active Omarchy theme: colours, font, corner radius and animation
speed.

The bar shows three glyphs:

- **Slash meter.** Three diagonal segments, like the light bar on the lid. One,
  two or three are lit for Quiet, Balanced or Performance.
- **Mode.** The current performance mode. In Auto it shows the Auto glyph with
  one to three marks for the mode running right now.
- **GPU.** A chip for Integrated and Hybrid, a card for Ultimate. A dot means a
  mode change is waiting for a reboot.

Left-click a glyph to open the control centre at its page. Right-click to
cycle the mode, middle-click to refresh. A thin accent line under a glyph shows
which one opened the panel.

## The control centre

The header carries the Slash mark, the model and board, and a one-line summary
of the mode, Auto and GPU. Under it, live readouts for CPU temperature, iGPU or
dGPU temperature, fan speed, and battery draw or charge rate. Sensors refresh
every two seconds, and only while the panel is open.

| Page | What it does |
| --- | --- |
| **Power** | Quiet / Balanced / Performance, or **Auto**: one mode on AC and another on battery. A custom **fan curve** per mode and fan, drawn as an eight-point graph with the live temperature marked. **Power limits** (SPL, SPPT, FPPT, dGPU boost, TGP, temperature target), each showing its firmware default. |
| **Graphics** | **Integrated**, **Hybrid** or **Ultimate** (MUX), each with what it costs in battery life. **Power by mode**: for the power source in use, what each mode allows (CPU boost clock or base clock, the dGPU power cap) and what it has really drawn on battery, with the battery life that gives. The **integrated GPU**: clock, load, memory and APU package power. The **discrete GPU**: P-state, clock, power against its cap, temperature, what is limiting it, which apps keep it awake, and how much battery life it is costing right now. **Refresh rate**: Auto (lowest on battery, highest on AC) or a fixed rate. **Panel overdrive.** |
| **Lighting** | Keyboard brightness. The Aura effects the firmware supports, with colour, second colour and speed. **Theme** lights the keys in the theme's accent. **Keep through theme changes** stops Omarchy recolouring the keyboard. A **backlight timeout**, optionally on battery only. **Slash**: on/off, animation, brightness, interval, and when it shows (boot, sleep, shutdown, on battery, low battery). |
| **Battery** | Charge, draw, health and cycle count. **Charge limit** with 60 / 80 / 100 presets or any value from 20 to 100. **Charge to 100% once.** |
| **System** | Boot sound. When the keyboard lights up (boot, awake, sleep, shutdown). **Hotkeys** setup. Which bar glyphs to show. A shortcut to ROG Control Center. |

Firmware settings this machine doesn't expose stay hidden. Nothing is
emulated.

### Keyboard

The panel works without a mouse:

| Key | Action |
| --- | --- |
| Arrows or `H` `J` `K` `L` | Move between controls. Up from the first row reaches the page tabs. |
| `Enter` / `Space` | Activate. On the fan graph, start or stop editing. |
| Left / Right | Change a slider or segmented choice, or nudge the hue. On the fan graph, pick a point. |
| Up / Down | On the fan graph while editing, move the point by 2%. |
| `Esc` | Leave the fan graph, otherwise close. |
| `Tab` / `Shift+Tab` | Move to the next bar panel, as everywhere in Omarchy. |

## How it behaves

- **Modes stay in step with Omarchy.** When you plug in or unplug, Omarchy's
  battery service applies its own power profile. G14 Controls writes its AC and
  battery modes into Omarchy's settings as well, so the two never fight.
  Choosing a fixed mode uses it on both power sources.
- **The dGPU is never woken to be measured.** Its temperature and power are read
  only while it is already awake. While it sleeps, the panel says so.
- **Power by mode is measured, not guessed.** Each mode's real limits live in
  the firmware and can't be read back. The table combines what can be read
  (each mode's CPU boost, the ranges the kernel allows on AC and on battery,
  any custom limits) with what this machine has been seen doing: average battery
  draw per mode, and the dGPU's power cap and peak draw while it is awake. It is
  kept in `~/.local/state/ayumad.g14-controls/learned`; delete that file to
  start over.
- **A held-down CPU clock is flagged.** If boost is on but the cores can't
  go past a lower limit, every mode is slower than it should be, and the
  Graphics page says so. **Try to raise the CPU limit** runs
  `g14ctl cpu-ceiling reset` in a terminal, asks first and uses `sudo`. It
  lifts a stale limit on the cores themselves, then reports whether anything
  else, such as the firmware, is still holding the clock. A firmware limit
  usually clears after a reboot.
- **GPU mode changes wait for a reboot.** The firmware queues the change. The
  bar and panel show the queued mode until the next boot; the running session is
  left alone.
- **Power limits need a custom fan curve.** This is an `asusd` rule: turning on
  custom limits also turns on that mode's custom fan curve.
- **Notifications replace each other.** Changing the mode, GPU or lighting
  repeatedly leaves a single G14 notification on screen.
- **Errors are shown, not swallowed.** `asusctl` reports some failures with exit
  code 0. The helper checks its output and the panel shows the reason.

## Requirements

- Omarchy with its Quickshell shell
- `asusd` running, with `asusctl` 6.5 or newer
- `jq`, and `pciutils` (`lspci`) for GPU names
- Optional: `nvidia-utils` for dGPU sensors, `wev` to capture hotkeys,
  `rog-control-center` for the shortcut on the System page

`g14ctl`, the bundled helper, runs as your user. The only command that uses
`sudo` is `cpu-ceiling reset`, and only when you run it in a terminal and agree. Like all Omarchy shell plugins, the plugin is not sandboxed: read the
code before you install it.

## Install

```sh
omarchy plugin add https://github.com/Ayumad/omarchy-g14-controls.git --enable
omarchy bar move ayumad.g14-controls --section right
```

### Settings

These live in the widget's entry in `~/.config/omarchy/shell.json`. The panel
sets most of them for you.

| Key | Default | Meaning |
| --- | --- | --- |
| `refreshIntervalSec` | `10` | How often the bar re-reads the machine state |
| `showProfileGlyph` | `true` | Show the mode glyph |
| `showGpuGlyph` | `true` | Show the GPU glyph |
| `refreshMode` | `"manual"` | `"auto"` switches the refresh rate with the power source |
| `keyboardIdleSec` | `0` | Turn the keyboard light off after this many idle seconds; `0` never does |
| `keyboardIdleBatteryOnly` | `true` | Use the backlight timeout only on battery |

## Hotkeys

On the **System** page, **Capture keys** opens `wev` so you can see which
symbol each G14 key sends. **Set up** runs a short wizard in a terminal. It
proposes these defaults, lets you change or skip each one, and asks for
confirmation before changing anything:

| Key | Default symbol | Action |
| --- | --- | --- |
| M4 / ROG | `XF86Launch1` | Open G14 Controls |
| Aura | `XF86Launch3` | Next keyboard effect |
| Mode | `XF86Launch4`, `XF86Fn_F5` | Next performance mode |
| F6 | `SUPER + SHIFT + S` | Omarchy screenshot |

The wizard writes only its own marked block in `~/.config/hypr/bindings.lua`.
It backs the file up first, then reloads and validates Hyprland. Run it again to
replace that block, or choose **Remove** to take it out.

To bind just the ROG key yourself:

```lua
o.bind("XF86Launch1", "G14 controls", "omarchy-shell shell toggle ayumad.g14-controls")
```

## Scripting

The shell answers IPC calls:

```sh
omarchy-shell ayumad.g14-controls toggle
omarchy-shell ayumad.g14-controls openPage graphics   # power, graphics, lighting, battery, system
omarchy-shell ayumad.g14-controls refresh
```

The helper also works on its own: `g14ctl help` lists every command. Some
examples:

```sh
g14ctl profile auto Performance Quiet
g14ctl battery limit 80
g14ctl aura breathe 88c0d0 - med
g14ctl status | jq .
```

## Compared with G-Helper

G14 Controls covers modes with automatic AC/battery switching, fan curves,
power limits, GPU modes, refresh rate and overdrive, Aura effects, Slash,
backlight timeout, charge limit, boot sound, sensors and hotkeys.

It does not cover:

- **Optimized GPU mode.** On this firmware a GPU mode change needs a reboot, so
  switching automatically with the power source would mean surprise reboots.
- **GPU overclocking and undervolting**, NVIDIA or AMD. No supported Linux
  interface exists for them.
- **AniMe Matrix GIFs and the audio visualiser.**
- **An on-screen performance overlay.**
- **The BIOS and driver update checker.**

## Remove

Before removing the plugin:

1. If hotkeys are set up, choose **Remove** on the System page, or run
   `g14ctl hotkeys remove`.
2. If **Keep through theme changes** is on, turn it off. That removes its
   theme hook.

```sh
omarchy plugin remove ayumad.g14-controls
```

## Development

```sh
node tests/model.test.js   # pure helpers in Model.js
bash -n g14ctl
omarchy restart shell      # QML in subfolders is not hot-reloaded
```

## License

MIT. See `LICENSE`.
