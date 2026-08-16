# Better Omarchy Timer

Countdown and pomodoro timer for [Omarchy](https://omarchy.org/), as a native shell bar widget.

The icon stays hidden until a timer is running. Click it to cancel. When the timer ends, Omarchy plays a sound and sends a notification.

Start a timer from a keybinding (or `omarchy-shell shell toggle better.omarchy-timer`): type `15m` or a pomodoro like `25m/5m`.

> [!IMPORTANT]
> Omarchy-specific. Depends only on packages already present on Omarchy.

## Install

```bash
omarchy plugin add https://github.com/severin-richner/omarchy-timer.git --enable
```

## Keybindings

In `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + ALT + T", "Set Timer", "omarchy-shell shell toggle better.omarchy-timer")
o.bind("SUPER + ALT + P", "Start Pomodoro Timer", "omarchy-shell shell call better.omarchy-timer start 25m/5m")
```

## Uninstall

```bash
omarchy plugin remove better.omarchy-timer --yes
```
