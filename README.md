# Wickborn: Lantern Arena

A 3D arena beat-'em-up for Android, made with Godot 4.3.

The sun has gone out. At the night festival, lantern-headed paper fighters compete for the flame that could relight it.

Everything here is original: names, characters, story, art, music and sound. Fighters, weapons, arenas and effects are built in code from simple shapes, and all audio is synthesised at start-up. The only outside assets are two open-licence fonts.

## Get the APK

1. Open the **Actions** tab and pick the latest **Build Android APK** run.
2. Download `wickborn-android-apk` from **Artifacts** and unzip it.
3. Copy `wickborn-lantern-arena.apk` to a 64-bit ARM Android phone and open it. Android will ask you to allow installs from that source.

The build runs on every push to `main`, or by hand with **Run workflow**. It is a debug build signed with a debug key, so it can't go on Google Play as it is. If the cached key expires on GitHub, the next build gets a new one, and you will need to uninstall the old version first, which deletes its save.

## Play

| Action | Touch | Keyboard |
| --- | --- | --- |
| Move | Drag on the left side | WASD |
| Attack (three-hit combo) | Attack | J |
| Jump, then attack in the air to slam | Jump | Space |
| Block standing still, dodge while moving | Guard | K |
| Flare, once the meter is full | Flare | L |

Guarding just before a hit lands parries it.

- **Tournament:** 16 Nights, each with two minion waves, a rival and a champion.
- **Endless Vigil:** waves that keep getting harder, for earning Glims.
- **Glims** drop from beaten fighters and broken props. Spend them on fighters, suits and training.

There are 54 playable fighters, 32 kinds of minion, 7 suits, 14 elements, 9 weapons and 8 Flares.

## Work on it

Open the folder in Godot 4.3. To run the tests:

```sh
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
```

| Folder | Contents |
| --- | --- |
| `data/` | Fighters, Nights, suits and the UI theme, as editable resources |
| `scripts/core/` | Resource types such as `CharacterData` |
| `scripts/autoload/` | Roster lookup, saving, game flow and sound |
| `scripts/combat/`, `scripts/arena/` | Fighting, enemy AI, waves, props and arenas |
| `scripts/visual/` | Fighter rigs, weapons, headgear and particles |
| `scripts/ui/`, `scenes/` | Screens, touch controls and scenes |
| `tests/` | Headless play-through, also run before each APK build |

To add a fighter, copy a file in `data/characters/`, give it a new `id`, and add it to `data/roster.tres`.

Progress is saved in `user://save_data.json`.

## Licences

Skranji and Alegreya Sans are used under the SIL Open Font License. Both licence texts are in `assets/fonts/`.
