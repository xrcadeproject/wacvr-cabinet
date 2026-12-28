# Changelog

## Unreleased

### Added

- Credits for the original [WACVR](https://github.com/xiaopeng12138/WACVR) and the people who made it, in `CREDITS.md`.
- Game notes reach the ring's touch cells.
- Sticky hands, touch area and note haptics need XRCade API 5.
- New button **Enter** on the tab **Controls**.
- **Cabinet lights** on the tab **Visuals** turns all lights on or off.
- New tab **Vibration**: a strength for taps, holds, slides, snaps, chains and the touch itself.

### Changed

- The lights are off until you turn **Cabinet lights** on. The game picture stays on.

### Fixed

- Touch works when XRCade is busy while the game starts. The game gave up on its touch panel when an answer came late, and touch stayed off until the next start.

## 1.0.0

First release as a package of its own. Before, this cabinet was a part of XRCade.

- Look, touch, lights and settings are the same. Your settings stay.
- The scripts are GDScript.
- Needs XRCade with API 4.
