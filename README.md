<h1 align="center">Sekmece</h1>

<p align="center">Offline top-down tank battle where every shell bounces off the maze walls, and one hit ends the round.</p>

<p align="center">
  <a href="docs/img/gameplay.webm"><img src="docs/img/gameplay-poster.svg" alt="Gameplay video: 1v1, 4 players and 5 players (20 s)" width="800"></a>
</p>

<p align="center">One match each at 1v1, 4 and 5 players, with the game's own sound.</p>

## Screenshots

<p align="center">
  <img src="docs/img/app-game.svg" alt="Sekmece gameplay" width="800">
</p>

<p align="center">
  <img src="docs/img/app-menu.svg" alt="Sekmece main menu" width="800">
</p>

<p align="center">
  <img src="docs/img/app-setup.svg" alt="Sekmece match setup" width="800">
</p>

## Features

- 1 to 4 local players and up to 7 bots; up to 8 tanks in one match
- Keyboard, mouse and gamepad; player one plays with `WASD` and the left mouse button out of the box
- Seven pickups: laser, frag bomb, gatling gun, homing missile, RC missile, shield and a drill that passes through walls
- A new maze every round, plus shareable map codes for replays of the same map
- Practice mode with an aiming path, and a replay of the last round
- Rule presets (classic, chaos, bullets only, fast, custom) and a custom rounds target
- Dark and light themes, tank numbers and patterns for colour-blind players, Turkish and English
- `Esc` pauses, `F11` toggles fullscreen, `F3` shows the debug overlay

## Installation

Build and run from source:

```bash
git clone https://github.com/colgecen/Sekmece.git
cd Sekmece
./sekmece --install
```

`--install` is a one-time step that lets you type `sekmece` (no `./`) to open the build menu:

```bash
sekmece
```

Prebuilt binaries are available on the [Releases](https://github.com/colgecen/Sekmece/releases) page.

## Usage

Run the app straight from source (press `Ctrl+C` to stop):

```bash
./sekmece
```

The menu opens with **Play** selected: choose players, bots, maze size and a rule preset, then press `Start`. Player one drives with `WASD` and aims and fires with the mouse; other players use the arrow keys, `I J K L` or the keypad, and gamepads are picked up automatically. Settings (controls, sound, video, accessibility, language) open from the main menu or the pause screen, and changing the theme, language or bindings takes effect at once. Matches, stats, settings and the last three rounds are stored in the game's user data folder.

## License

This project is licensed under the [Apache-2.0](LICENSE) license.
