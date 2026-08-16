# Better Omarchy Timer

Countdown and pomodoro timer for [Omarchy](https://omarchy.org/), as a native shell bar widget.

Left-click the bar icon to set a duration (`15m`) or pomodoro (`25m/5m`). Right-click cancels. When the timer ends, Omarchy plays a sound and sends a notification.

> [!IMPORTANT]
> Omarchy-specific. Depends only on packages already present on Omarchy.

## Install

```bash
omarchy plugin add https://github.com/severin-richner/omarchy-timer.git --enable
```

## Optional keybindings

In `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + ALT + T", "Set Timer", "omarchy-shell shell toggle better.omarchy-timer")
o.bind("SUPER + ALT + P", "Start Pomodoro Timer", "omarchy-shell shell call better.omarchy-timer start 25m/5m")
```

## Uninstall

```bash
omarchy plugin remove better.omarchy-timer --yes
```
