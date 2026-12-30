# WACVR cabinet

A cabinet for [XRCade](https://github.com/xrcadeproject/xrcade): a ring of 240 touch cells around a round screen. XRCade shows the picture of the game that runs on your PC and passes on touch, buttons, lights and cards. This repository has no game in it.

Based on [WACVR](https://github.com/xiaopeng12138/WACVR) by [xiaopeng12138](https://github.com/xiaopeng12138) and contributors, see [Credits](#credits).

![The cabinet](thumbnail.png)

## Install

1. In XRCade, open **Cabinets** on the settings panel and press **Add from GitHub**.
2. Paste `https://github.com/xrcadeproject/wacvr-cabinet`.
3. Put the cabinet into a place of the room.
4. Start your game. On the page **WACVR**, press **Choose game…** and pick it.

It needs XRCade with API 5 or newer. Settings of the cabinet from an older XRCade stay.

## Touch

- It does not matter whether a loader or an IO DLL emulates the touch panel: while XRCade runs, the touch comes from XRCade.
- The right half of the ring is on port `COM3`, the left half on `COM4`, both with 115200 baud. The PC needs no real port.
- Cells 1 to 120 are the left half, 121 to 240 the right one. Cells 1 to 30 and 121 to 150 lie next to the screen.
- Start XRCade before the game, or restart the game when touch does not react.

## Test and Service

Sent as keys, the buttons only work when their keys are the ones your loader listens to: compare them on the tab **Setup**, group **Button keys**. With **Send operator buttons by: I/O board**, on the tab **Setup**, group **I/O board**, the keys do not matter.

## Lights

The ring shows the colours that the game sends to its LED board. This needs XRCade 0.3.0, but no game profile and no LED board. Start XRCade before the game. If your own [profile](https://github.com/xrcadeproject/xrcade/blob/main/docs/game-state.md#led-colours) has `leds`, those count, with 480 LEDs, two per cell. While no colours arrive, touched cells light up white and fade out.

**Cabinet lights** is on by default. The lights are dark while the game does not run and light up when it runs.

The light lines of the control panel follow the game's I/O board (bytes 4, 5 and 6 of the `Unique` outputs). They are white until the game sends a colour.

## Settings

| Tab | Settings |
|---|---|
| Play | **Start game** and **Stop game**, with whether the game is off, starting, running or stopping. Enter, the key most loaders show a card with. Test, Service, Coin, Volume up and down, sent as keys or by the I/O board |
| Look | Brightness and warmth of the picture, statistics banner, the 3D effect and its depth, cabinet lights (on by default; dark while the game does not run), ring LED brightness. Groups: ring LEDs, their colours from the game, panel light, cabinet brightness (More lights); fit to the opening, idle screen, reflections (Screen) |
| Touch | Size and height of the touch cells, show touch cells, whether hands stop at the cabinet. Group: the vibration strength of the touch, taps, holds, slides, snaps and chains (Vibration) |
| Setup | Program, start file and custom resolution. Groups: card file and card key (Card reader); keys of the buttons (Button keys); **Send operator buttons by**, **I/O board program**, **Emulate the I/O board** (I/O board); English number format, capture frame limit, serial port speed (Advanced) |

**3D effect (experimental)** is on the tab **Look**, off by default: one switch and one **Depth** slider (100 %, 20 to 150 % in steps of 10). During a song the picture goes back behind the glass as a measured tunnel. In every other screen it is shown as up to five 2.5D layers. Nothing comes out of the glass, and other players see the flat picture.

The **statistics banner** above the cabinet shows what a game draws below its round play field while a song plays. It stays closed when there is nothing.

## Develop

1. Set up an XRCade checkout, see its [README](https://github.com/xrcadeproject/xrcade#readme).
2. Clone this repository to `mods/ring` in it: `git clone https://github.com/xrcadeproject/wacvr-cabinet mods/ring`
3. Open the project in Godot once, so that the files are imported. The cabinet is in the list like any other.

| Path | What |
|---|---|
| `ring_cab.tscn` | The cabinet |
| `scripts/` | GDScript. No C#: a package cannot have it |
| `Models/` | The model and its textures |
| `Source/` | Where the model comes from. Not part of the package |
| `tools/generate-ring-cabinet.py` | Makes the model and its collision shapes in Blender |
| `tests/` | Test of the touch protocol and the LED order, without a game |

Run the test from the folder of the XRCade project:

```powershell
godot --headless --xr-mode off --audio-driver Dummy --path . --script res://mods/ring/tests/touch_test.gd
```

How cabinets are made and which nodes they can use: [creating-cabinets.md](https://github.com/xrcadeproject/xrcade/blob/main/docs/creating-cabinets.md), [api.md](https://github.com/xrcadeproject/xrcade/blob/main/docs/api.md).

To try the package file: `godot --headless --xr-mode off --path . --script res://addons/xrcade_kit/export_package.gd -- --id=ring --out=ring.xrcade`

## Release

The rules for commits and version numbers are in [CONTRIBUTING.md](CONTRIBUTING.md).

Every push to `dev` makes a preview, for players who chose the preview channel. When the preview is good, `dev` is merged into `main`. For a release:

1. Describe the changes below `## Unreleased` in `CHANGELOG.md`. Raise `min_api` in `manifest.json` when the cabinet uses something newer.
2. On GitHub, open **Actions**, **Release**, **Run workflow**, keep the branch `main`, choose **release** and type the version, such as `1.0.1`.

The workflow sets the version, makes the package and the release. Players get it as an update.

## Credits

The model, textures and touch protocol data come from the original [WACVR](https://github.com/xiaopeng12138/WACVR) (GPL-3.0). Design by [V17AMax](https://github.com/V17AMax), rework of the model and textures by [Yasu3D](https://github.com/Yasu3D). What was used and everybody who contributed: [CREDITS.md](CREDITS.md).

## Licence

GPL-3.0, see [LICENSE](LICENSE).
