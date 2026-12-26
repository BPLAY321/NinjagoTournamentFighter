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
- **Idle Realm:** an AFK gacha team RPG, played inside the game. The lobby puts your featured hero on a turning dais and an AFK chest that breathes light while it fills with Upgrade Gold, Hero EXP and Awakening Materials for up to 24 hours away; tap the chest and it throws coins. A battle is played out in a live 3D ring: five fighters a side, two in front and three behind, who lunge or fire glowing elemental shots on their own ATB clock, with health and Rage drawn over their heads, damage numbers thrown inside the view, and Ultimates that dim the arena for a burst. The Astral Gate opens a turning portal in the rarity of the pull, turns the cards over one at a time and stands the best fighter in the 3D lobby behind them. The endless campaign numbers its stages 1-1, 1-2 and so on, with a champion every tenth stage. Heroes go from one to ten stars, from level 1 to 100 and carry four pieces of gear; the Astral Gate summons them with Astral Gems, which come only from achievements and the ranked arena, never from idling.
- **Endless Dojo:** random squads that keep getting harder. A random boss arrives every 3 to 5 waves, and from wave 10 sometimes two at once. Bosses can be Frenzied, Ironclad or Storm-Charged.
- **Abyssal Swarm:** five arenas and an endless setting. Ten waves with up to 118 foes at once, or wave after wave until you fall. You steer, dash and use the Flare; your weapon and skills strike by themselves. Shards fill a bar, and each level lets you choose one of three cards. A skill at its last level awakens once you hold its relic. Elites and champions leave chests, and the last champion ends the night.
- **Glims** drop from beaten fighters and broken props. Spend them on fighters, suits and training.

There are 169 playable fighters, 32 kinds of minion, 7 suits, 14 elements and 8 Flares. Training goes to level 30 per stat, while the Idle Realm takes its own heroes to level 100.

Fighters are grouped by weapon type:

| Type | Fighters | Style |
| --- | --- | --- |
| Blades & Katanas | 13 | Fast combos and dashing slashes |
| Greatweapons & Polearms | 27 | Slow, heavy sweeps |
| Dual Weapons & Claws | 15 | Many quick hits, short dodge pause |
| Ranged & Firearms | 23 | Shots at mid range |
| Arcane & Catalysts | 27 | Spells that hit an area |
| Gauntlets & Martial Arts | 39 | Very fast punches, uppercuts and ground slams |
| Nunchaku & Chains | 14 | Spinning flurries that hit all around |
| Spears & Lances | 11 | Long thrusts, sweeps and a dashing lunge |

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
| `assets/icons/` | The app icon in every size Android asks for |
| `assets/fabrics/`, `assets/faces/` | Cloth, trim, emblem and face textures, made by `tools/` |
| `scripts/ui/`, `scenes/` | Screens, touch controls, the portrait painter and the Idle ring |
| `tests/` | Headless play-through, also run before each APK build |
| `tools/` | Scripts that rebuild the audio, face and cloth textures, portraits, fonts and the translation tables |

To add a fighter, copy a file in `data/characters/`, give it a new `id`, and add it to `data/roster.tres`. Then add the new texts to every file in `data/locale/`. Nothing else is needed for their picture: every portrait in the game is painted from the fighter's own look by `PortraitIconCache` the first time a screen asks for one, then kept in memory and in `user://portrait_icons/`. A fighter with copper hair, green eyes and a gold-tipped fringe gets copper hair, green eyes and a gold-tipped fringe, in the roster, the shop, the formation, the gate and the Idle roster alike.

The app icon is Pip Halfpenny, the Spark of the Night Market. `tools/make_icon.py` writes `icon.svg`, the PNG sizes in `assets/icons/` and the two layers of the Android adaptive icon, and the exporter is pointed at them, so the phone's home screen shows her rather than the engine's robot.

If a translation needs a character the fonts lack, the tests fail and name it. Run `tools/build_fonts.py` to add it.

Progress is saved in `user://save_data.json`. The Idle Realm keeps its gold, heroes, formation and ladder in `user://idle_rpg.json`, so idle progress can never spoil a fight's save.

Music is synthesised into `assets/audio/bgm/`: a main hub theme, an idle lobby and an idle battle track, three kinds of action music (crimson fantasy, martial tournament and courtroom mystery), a boss theme and the Abyssal Swarm. `AudioManager` crossfades between them as the mode, the fighter's element and a boss change.

Pictures and sound can be tuned for older phones in Settings: a frame-rate cap (60, 30 or unlimited), a picture sharpness choice that draws the 3D view below the screen resolution, and the high quality switch for MSAA and shadows. A loading screen covers every change of scene, with a tip, while the next scene is built on a worker thread.

## Licences

Exo 2, Alegreya Sans, M PLUS Rounded 1c, Noto Sans SC and Noto Sans KR are used under the SIL Open Font License. The licence texts are in `assets/fonts/`. The last three are cut down to everyday characters.
