# Wickborn: Lantern Arena

A 3D arena beat-'em-up for Android, made with Godot 4.3.

The sun has gone out. At the night festival, fighters and fairy-tale heroes compete for the flame that could relight it.

The names, designs, story, art, music and sound are original. Some fighters are new takes on public-domain figures from fairy tales and folklore, such as Red Riding Hood, the Snow Queen, Sun Wukong and Mulan. Fighters, weapons, arenas and effects are built in code and drawn with a cel shader. All music and sound effects were synthesised by `tools/compose_audio.py`. The only outside assets are five open-licence fonts.

The game is in English, Russian, Simplified Chinese, Japanese and Korean. It starts in the phone's language, and you can change it in the main menu, the settings or the pause menu.

## Get the APK

1. Open the **Actions** tab and pick the latest **Build Android APK** run.
2. Download `wickborn-android-apk` from **Artifacts** and unzip it.
3. Copy `wickborn-lantern-arena.apk` to a 64-bit ARM Android phone and open it. Android will ask you to allow installs from that source.

The build runs on every push to `main`, or by hand with **Run workflow**. It is a debug build signed with a debug key, so it can't go on Google Play as it is. If the cached key expires on GitHub, the next build gets a new one, and you will need to uninstall the old version first, which deletes its save.

## Play

| Action | Touch | Keyboard |
| --- | --- | --- |
| Move | Drag on the left side | WASD |
| Attack (three- or four-hit combo) | Attack | J |
| Jump, then attack in the air to slam | Jump | Space |
| Block standing still, dodge while moving | Guard | K |
| Flare, once the meter is full | Flare | L |

Guarding just before a hit lands parries it.

- **Tournament:** 16 Nights, each with two minion waves, a rival and a champion.
- **Endless Dojo:** random squads that keep getting harder. A random boss arrives every 3 to 5 waves, and from wave 10 sometimes two at once. Bosses can be Frenzied, Ironclad or Storm-Charged.
- **Glims** drop from beaten fighters and broken props. Spend them on fighters, suits and training.

There are 74 playable fighters, 32 kinds of minion, 7 suits, 14 elements and 8 Flares.

Fighters are grouped by weapon type:

| Type | Fighters | Style |
| --- | --- | --- |
| Blades & Katanas | 9 | Fast combos and dashing slashes |
| Greatweapons & Polearms | 15 | Slow, heavy sweeps |
| Dual Weapons & Claws | 6 | Many quick hits, short dodge pause |
| Ranged & Firearms | 9 | Shots at mid range |
| Arcane & Catalysts | 13 | Spells that hit an area |
| Gauntlets & Martial Arts | 9 | Very fast punches, uppercuts and ground slams |
| Nunchaku & Chains | 7 | Spinning flurries that hit all around |
| Spears & Lances | 6 | Long thrusts, sweeps and a dashing lunge |

## Work on it

Open the folder in Godot 4.3. To run the tests:

```sh
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
```

| Folder | Contents |
| --- | --- |
| `data/` | Fighters, Nights, suits and the UI theme, as editable resources |
| `data/locale/` | One JSON file per language, with the English text as the key |
| `scripts/core/` | Resource types such as `CharacterData` |
| `scripts/autoload/` | Roster lookup, saving, languages, game flow and sound |
| `scripts/combat/`, `scripts/arena/` | Fighting, enemy AI, waves, props and arenas |
| `scripts/visual/`, `shaders/` | Anime bodies, weapons, animation, ruins, trails, particles and cel shading |
| `assets/audio/` | Music and sound effects |
| `scripts/ui/`, `scenes/` | Screens, touch controls and scenes |
| `tests/` | Headless play-through, also run before each APK build |
| `tools/` | Scripts that rebuild the audio, face textures, portraits and fonts |

To add a fighter, copy a file in `data/characters/`, give it a new `id`, and add it to `data/roster.tres`. Then run `tools/render_portraits.tscn` in the editor and add the new texts to every file in `data/locale/`.

If a translation needs a character the fonts lack, the tests fail and name it. Run `tools/build_fonts.py` to add it.

Progress is saved in `user://save_data.json`.

## Licences

Exo 2, Alegreya Sans, M PLUS Rounded 1c, Noto Sans SC and Noto Sans KR are used under the SIL Open Font License. The licence texts are in `assets/fonts/`. The last three are cut down to everyday characters.
