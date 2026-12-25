# Wickborn: Lantern Arena

A 3D arena beat-'em-up for Android, made with Godot 4.3.

The sun has gone out, and the Shattered Grimoire has spilled its fairy tales into one endless night. Fighters and storybook heroes compete for the flame that could relight it, while the Blighted Mirror sends out its swarm.

The names, designs, story, art, music and sound are original. Some fighters are new takes on public-domain figures from fairy tales and folklore, such as Red Riding Hood, the Snow Queen, Sun Wukong and Mulan. Fighters, weapons, arenas and effects are built in code and drawn with a cel shader. All music and sound effects were synthesised by `tools/compose_audio.py`. The only outside assets are five open-licence fonts.

The game is in English, Russian, Simplified Chinese, Japanese and Korean. It starts in the phone's language, and you can change it in the main menu, the settings or the pause menu.

## Get the APK

1. Open the **Actions** tab and pick the latest **Build Android APK** run.
2. Download `wickborn-android-apk` from **Artifacts** and unzip it.
3. Copy `wickborn-lantern-arena.apk` to a 64-bit ARM Android phone and open it. Android will ask you to allow installs from that source.

The build runs on every push to `main`, or by hand with **Run workflow**. It is a debug build signed with a debug key, so it can't go on Google Play as it is. If the cached key expires on GitHub, the next build gets a new one, and you will need to uninstall the old version first, which deletes its save.

## Play

| Action | Touch | Keyboard | Xbox | PlayStation | Switch |
| --- | --- | --- | --- | --- | --- |
| Move | Drag on the left side | WASD | Left stick, D-pad | Left stick, D-pad | Left stick, D-pad |
| Attack (three- or four-hit combo) | Attack | J | X | □ | Y |
| Heavy attack | Heavy | U | Y | △ | X |
| Jump, then attack in the air to slam | Jump | Space | A | ✕ | B |
| Block standing still, dodge while moving | Guard | K | B | ○ | A |
| Flare, once the meter is full | Flare | L | RT or LT | R2 or L2 | ZR or ZL |
| Pause | Pause | Esc | Menu | Options | + |
| Switch pages in menus | Tap | Q, E | LB, RB | L1, R1 | L, R |

Guarding just before a hit lands parries it. The game can be played with a controller alone. Touch controls hide while you use one and come back when you touch the screen.

- **Tournament:** 32 Nights across three sagas, each with two minion waves, a rival and a champion. The four milestone Nights (20, 24, 28 and 32) end with two champions in the ring at once.
- **Idle Realm:** lamps gather Glims while the game is closed, up to a store the player can deepen with lanterns. Keepers raise the rate, and everything is collected with one tap.
- **Endless Dojo:** random squads that keep getting harder. A random boss arrives every 3 to 5 waves, and from wave 10 sometimes two at once. Bosses can be Frenzied, Ironclad or Storm-Charged.
- **Abyssal Swarm:** five arenas and an endless setting. Ten waves with up to 118 foes at once, or wave after wave until you fall. You steer, dash and use the Flare; your weapon and skills strike by themselves. Shards fill a bar, and each level lets you choose one of three cards. A skill at its last level awakens once you hold its relic. Elites and champions leave chests, and the last champion ends the night.
- **Glims** drop from beaten fighters and broken props. Spend them on fighters, suits and training.

There are 106 playable fighters, 32 kinds of minion, 7 suits, 14 elements and 8 Flares. Training goes to level 30 per stat.

Fighters are grouped by weapon type:

| Type | Fighters | Style |
| --- | --- | --- |
| Blades & Katanas | 10 | Fast combos and dashing slashes |
| Greatweapons & Polearms | 22 | Slow, heavy sweeps |
| Dual Weapons & Claws | 9 | Many quick hits, short dodge pause |
| Ranged & Firearms | 15 | Shots at mid range |
| Arcane & Catalysts | 21 | Spells that hit an area |
| Gauntlets & Martial Arts | 11 | Very fast punches, uppercuts and ground slams |
| Nunchaku & Chains | 9 | Spinning flurries that hit all around |
| Spears & Lances | 9 | Long thrusts, sweeps and a dashing lunge |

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
| `scripts/autoload/` | Roster lookup, saving, languages, game flow, sound and gamepads |
| `scripts/combat/`, `scripts/arena/` | Fighting, enemy AI, waves, props and arenas |
| `scripts/swarm/`, `shaders/swarm/` | The Abyssal Swarm: pooled crowd, shots and shards, skills, relics and waves |
| `scripts/visual/`, `shaders/` | Anime bodies, weapons, animation, ruins, trails, particles and cel shading |
| `assets/audio/` | Music and sound effects |
| `assets/fabrics/`, `assets/faces/` | Cloth, trim, emblem and face textures, made by `tools/` |
| `scripts/ui/`, `scenes/` | Screens, touch controls and scenes |
| `tests/` | Headless play-through, also run before each APK build |
| `tools/` | Scripts that rebuild the audio, face and cloth textures, portraits and fonts |

To add a fighter, copy a file in `data/characters/`, give it a new `id`, and add it to `data/roster.tres`. Then run `tools/render_portraits.tscn` in the editor and add the new texts to every file in `data/locale/`.

If a translation needs a character the fonts lack, the tests fail and name it. Run `tools/build_fonts.py` to add it.

Progress is saved in `user://save_data.json`. The Idle Realm keeps its own light in `user://idle_realm.json`, so idle progress can never spoil a fight's save.

Pictures and sound can be tuned for older phones in Settings: a frame-rate cap (60, 30 or unlimited), a picture sharpness choice that draws the 3D view below the screen resolution, and the high quality switch for MSAA and shadows. A loading screen covers every change of scene, with a tip, while the next scene is built on a worker thread.

## Licences

Exo 2, Alegreya Sans, M PLUS Rounded 1c, Noto Sans SC and Noto Sans KR are used under the SIL Open Font License. The licence texts are in `assets/fonts/`. The last three are cut down to everyday characters.
