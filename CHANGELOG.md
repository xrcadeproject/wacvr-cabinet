# Changelog

## Unreleased

### Added

- Credits for the original [WACVR](https://github.com/xiaopeng12138/WACVR) and the people who made it, in `CREDITS.md`.
- Game notes reach the ring's touch cells.
- Sticky hands, touch area and note haptics need XRCade API 5.
- New button **Enter** on the tab **Play**.
- **Cabinet lights** on the tab **Look** turns all lights on or off.
- New group **Vibration** on the tab **Touch**: a strength for taps, holds, slides, snaps, chains and the touch itself.
- **Start game** and **Stop game** on the tab **Play**, with whether the game is off, starting, running or stopping. **Setup** holds the program, the card reader, the button keys, the I/O board and the advanced rows.
- **Custom resolution** on the tab **Setup** sizes the game's window, from 45% to 400% of 1080 × 1920. Off keeps the game's own size.
- **3D effect (experimental)** on the tab **Look**, off by default: one switch and one **Depth** slider. During a song the picture goes back behind the glass as a measured tunnel; in every other screen it is shown as 2.5D layers.

### Changed

- The settings are on the tabs **Play**, **Look**, **Touch** and **Setup**. Rows that few players need sit in groups that open when pressed.
- **Cabinet lights** is on by default. The lights are dark while the game does not run and light up when it runs. The game picture stays on.

### Fixed

- Touch works next to a loader that emulates the touch panel. That emulation no longer has to be off.
- The ring shows the game's colours without a game profile ([#2](https://github.com/xrcadeproject/wacvr-cabinet/issues/2)), without an LED board and without a loader that emulates one. Needs XRCade 0.3.0.
- Touch works when XRCade is busy while the game starts. The game gave up on its touch panel when an answer came late, and touch stayed off until the next start.

## 1.0.0

First release as a package of its own. Before, this cabinet was a part of XRCade.

- Look, touch, lights and settings are the same. Your settings stay.
- The scripts are GDScript.
- Needs XRCade with API 4.
