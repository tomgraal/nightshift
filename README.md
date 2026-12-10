# Night Shift

**A plugin for [Omarchy](https://omarchy.org) that turns the night light on and off by itself: at set times, or from sunset to sunrise wherever your time zone is.**

It is a bar widget for the Omarchy shell (4.5 / 4.6+, Qt 6.12): a moon in the bar, and a card to set it up. It works on a bar at any edge, top, bottom, left or right, and follows the Omarchy theme and language (shown here in French).

![The Night Shift card, open under its moon in the Omarchy bar](docs/card.png)

## In the bar

- **Left click** on the moon: the settings card.
- **Right click**: turn the night light on or off right now.
- **Hover**: until when it stays on, or from when it comes on.

## The card

- The **switch** turns the night light on or off right now. That holds until the next scheduled switch.
- **Manual**: nothing happens by itself.
- **Times**: from one time to another, in quarter hours (− and +, or the mouse wheel).
- **Sun**: from sunset to sunrise, worked out each day for your time zone's place (the city it is named after, from tzdata's zone table). Change the time zone and it follows.
- **Warmth**: from 2500 K (very warm) to 5500 K, applied live while you drag the slider.

## Install

Omarchy loads plugins from `~/.config/omarchy/plugins/`:

```bash
git clone https://github.com/tomgraal/nightshift.git ~/.config/omarchy/plugins/vifluche.nightshift
omarchy bar put vifluche.nightshift --after omarchy.indicators
```

Omarchy's own night light indicator is then redundant. To hide it and keep the other indicators:

```bash
omarchy bar set omarchy.indicators items '["PasswordlessSudo","PasswordlessLogin","ScreenRecording","RemoteSession","Reminder","Dnd","StayAwake"]' --json
```

## Keybindings

```bash
omarchy-shell vifluche.nightshift toggle   # open or close the card
omarchy-shell vifluche.nightshift light    # turn the night light on or off now
```

## How it works

The widget does the switching itself at the scheduled times, through `hyprctl hyprsunset`, and checks every 30 seconds, which also catches up after a suspend. It never restarts `hyprsunset`: two restarts close together leave it running without its socket, deaf to every command. It also writes the same times into `~/.config/hypr/hyprsunset.conf`, for the start of the session. In manual mode it leaves alone a file it did not write.

Omarchy keeps its night light service for its own widgets, so this plugin drives `hyprsunset` directly, then asks Omarchy to read the state again (`omarchy-shell nightlight refresh`), so that `omarchy toggle nightlight` and the Omarchy menu stay in step with it.

Settings live in the widget's entry in `~/.config/omarchy/shell.json`: `mode` (`manual`, `schedule`, `sun`), `start` and `end` (`"21:00"`), and `temperature`.

## Development

After changing the code, restart the shell with `omarchy restart shell`: hot reloading doesn't recreate this widget.

The tests cover the sun times (Paris in December and June, polar night), reading the zone table, schedules that cross midnight, and the file written for hyprsunset:

```bash
node tests/model.test.js
```

`tests/lint.sh` lints the QML the way Omarchy lints its own shell: against the installed shell's `qs.*` modules, with its `.qmllint.ini`, and no warning allowed. A bare `qmllint -I "$OMARCHY_PATH/shell"` can't find those modules, which Quickshell only makes up at run time, so it only reports that.

```bash
tests/lint.sh
omarchy plugin validate .
```

The interface is translated into English and French (`i18n/`). Other languages fall back to English.

## License

MIT
