#!/usr/bin/env python3
"""Writes the thirty-one Resonators -- the dojo, the literature club and the turnabout court --
and hangs them in the roster manifest.

Run from the repository root:  python3 tools/make_resonators.py

Every one of them is an original fighter: the silhouettes, hairstyles, outfits and abilities are
homages, never copies, and all of the names, titles and stories here are new.
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

CHAR_HEAD = """[gd_resource type="Resource" script_class="CharacterData" load_steps=4 format=3]

[ext_resource type="Script" path="res://scripts/core/character_data.gd" id="1"]
[ext_resource type="Script" path="res://scripts/core/fighter_look.gd" id="2"]

[sub_resource type="Resource" id="look"]
script = ExtResource("2")
"""

ELEMENT = {"FLAME": 0, "STORM": 1, "STONE": 2, "FROST": 3, "TIDE": 4, "GALE": 5, "THORN": 6,
           "INK": 7, "GLASS": 8, "BRASS": 9, "SPORE": 10, "ECHO": 11, "LUMEN": 12, "VOID": 13}
ULTIMATE = {"orbit": 0, "quake": 1, "dash": 2, "beam": 3, "rain": 4, "wyrm": 5, "nova": 6, "tether": 7}
BEHAVIOUR = {"brawler": 0, "slinger": 1, "brute": 2, "duelist": 3, "boss": 4}

DOJO = "The Starfall Dojo"
CLUB = "The Literature Club"
COURT = "The Turnabout Court"

# id, name, title, bio, art, ultimate title, weapon, element, ultimate, behaviour,
# scale, health, power, speed, defence, flare, price, colours, hair, outfit, mood, build
RESONATORS = [
    # --- The Starfall Dojo: nineteen martial artists, all with their fists --------------------
    ("sol_emberfist", "Sol Emberfist", "Sunflare Martial Legend",
     "Grew up in the hills where the training is a walk to the river and back, a thousand times. "
     "Still counts the walk as the best part of the day, and the beam as the loudest.",
     "Sunflare Kata", "Eighty Thousand Suns", "gauntlets", "FLAME", "beam", "brawler",
     1.0, 128, 15, 8.2, 9, 1.0, 2600,
     ("#f0c9a4", "#2a2620", "#191713", "#3a3630", "#e8873a", "#a24f22", "#fdf0d8", "#f2c14e"),
     ["cap", "flame", "sides"], ["tunic", "sash", "trousers", "bracers", "boots", "gloves"], "fierce", 1.05),
    ("prince_varga", "Varga, the Royal Pride", "Prince of the Broken Throne",
     "Was promised a kingdom and given a crater. Wears the armour anyway, because a prince is "
     "what he says he is, and the crater has learned to keep quiet.",
     "Royal Guard", "Final Radiance", "gauntlets", "LUMEN", "nova", "duelist",
     1.0, 124, 16, 8.0, 10, 1.0, 2700,
     ("#e8c2a0", "#2b2b33", "#14141a", "#3d3d4a", "#2f3f7a", "#c8cede", "#f6f2e8", "#d9c070"),
     ["cap", "flame", "slick"], ["armor", "pauldrons", "greaves", "bracers", "belt", "cape"], "smug", 1.05),
    ("sage_verdigris", "Verdigris", "Emerald Demon Sage",
     "Keeps a garden on a rooftop that has no soil, and a student who never listens. Considers "
     "both to be going well.",
     "Weighted Palm", "Piercing Verdict", "gauntlets", "THORN", "beam", "brute",
     1.08, 132, 14, 7.6, 11, 1.0, 2400,
     ("#8fc47a", "#d64a4a", "#2f5a34", "#6fae6a", "#5a3f8f", "#2c1f45", "#f2ead2", "#d6d2c0"),
     ["cap", "crest", "short"], ["robe", "sash", "trousers", "boots", "bracers", "cape"], "calm", 1.12),
    ("monk_sixdots", "Six Dots", "Solar Shaolin Striker",
     "Six dots, one for each time he was told he was too short for this. He has been counting "
     "ever since, and he is up to six.",
     "Six-Dot Palm", "Cutting Disc", "wind_gauntlets", "LUMEN", "dash", "brawler",
     0.94, 116, 14, 8.6, 8, 1.0, 1900,
     ("#e6bc94", "#2f2a24", "#161410", "#3a332c", "#e08a3a", "#8f4d1e", "#fff3dc", "#e8c07a"),
     ["cap", "blunt", "short"], ["tunic", "sash", "trousers", "bracers", "boots", "gloves"], "smug", 0.92),
    ("chrono_lavender", "Lavender Vanguard", "Chrono Vanguard",
     "Came back from a war that has not happened yet to stop it, and found the same war waiting "
     "with her name on it. Fights it anyway, with a jacket that survived the trip.",
     "Rush Cascade", "Burning Departure", "gauntlets", "STORM", "dash", "duelist",
     1.0, 122, 15, 8.8, 9, 1.0, 2300,
     ("#f2cba8", "#6b5aa0", "#2a2140", "#b8a8dc", "#3a3550", "#1c1b28", "#f2ece0", "#b0b6c8"),
     ["cap", "parted", "short"], ["jacket", "trousers", "boots", "gloves", "belt", "scabbard"], "calm", 1.0),
    ("scholar_violet", "Violet Scholar", "Awakened Scholar",
     "Reads two books at once and remembers three. When the fight starts he closes the book, "
     "which is the only warning anyone gets.",
     "Bookmark Palm", "Latent Thunderclap", "gauntlets", "VOID", "quake", "brawler",
     1.0, 124, 15, 7.8, 9, 1.0, 2200,
     ("#e8c2a0", "#2a2233", "#12101a", "#4a3d63", "#4b2f7a", "#221636", "#efe8f8", "#c8b070"),
     ["cap", "bangs", "short"], ["robe", "sash", "trousers", "gloves", "boots", "scabbard"], "calm", 1.0),
    ("titan_verdant", "Verdant Titan", "Berserk Fury Titan",
     "Was born in a crater and has been trying to fill it ever since. Everything he hits is the "
     "crater. He is very sorry about the crater.",
     "Rage Slam", "Crater Again", "beast_claws", "STORM", "quake", "brute",
     1.24, 156, 18, 6.2, 12, 1.0, 2900,
     ("#c9d8a8", "#7ac44a", "#245028", "#a8dc6a", "#3a5a2a", "#16240f", "#f0f5d8", "#9fb07a"),
     ["cap", "clusters", "mane"], ["pelt", "trousers", "bracers", "boots", "fur", "belt"], "fierce", 1.38),
    ("scout_ferra", "Ferra", "Emerald Recon",
     "Flies the little scout ship and does the shouting. Wears the armour of a much bigger army, "
     "on the grounds that it looks convincing from a distance.",
     "Kick Volley", "Scout's Gambit", "wind_gauntlets", "GALE", "dash", "duelist",
     0.92, 108, 13, 9.2, 8, 1.0, 2000,
     ("#8fc47a", "#f0f0ea", "#2a3a28", "#c8d8c0", "#4a5a80", "#22283a", "#f8fbff", "#c0c8b8"),
     ["cap", "short", "bob"], ["shirt_sleeves", "jacket", "trousers", "cuffed_boots", "gloves", "holsters"], "smug", 0.9),
    ("deity_violet", "Violet Remembrance", "Violet Destruction Deity",
     "Has ended nine worlds and been asked to dinner at all of them. Comes for the food, stays "
     "for the argument, and never tells anyone which hand does the erasing.",
     "Cat's Cradle", "Unmaking Orb", "gauntlets", "VOID", "orbit", "slinger",
     1.02, 130, 17, 8.4, 10, 1.0, 3200,
     ("#d8b8d8", "#3a2a4a", "#1a1226", "#6a4a8a", "#5a3f8f", "#241a38", "#f6ecff", "#d8c078"),
     ["cap", "slick", "short"], ["robe", "high_collar", "sash", "trousers", "gloves", "boots"], "smug", 1.0),
    ("emperor_frost", "Emperor of Frost", "Sovereign of the White Court",
     "Rules a court of one and holds a grudge for two. His tail is the only part of him that has "
     "ever been described as friendly.",
     "Finger Frost", "Golden Reign", "gauntlets", "FROST", "rain", "slinger",
     1.0, 120, 16, 8.6, 9, 1.0, 3000,
     ("#e8eef8", "#c84a4a", "#f2f6ff", "#a8d8f0", "#f0f4fa", "#8a9ab8", "#fdfdff", "#e0b040"),
     ["cap", "slick", "short"], ["armor", "high_collar", "trousers", "greaves", "bracers", "fins"], "smug", 1.0),
    ("perfect_chrysalis", "Perfect Chrysalis", "Perfect Bio-Android",
     "Was made to be the last of something. Has decided, politely, to be the first of something "
     "else, and is still working out what.",
     "Speckled Guard", "Solar Bloom", "gauntlets", "SPORE", "nova", "brawler",
     1.06, 134, 16, 7.8, 11, 1.0, 3100,
     ("#c8e0b0", "#2f6a3a", "#1c3a22", "#8fd06a", "#2f5a34", "#16281a", "#f0fbe0", "#c8d06a"),
     ["cap", "crest", "short"], ["armor", "lamellar", "trousers", "greaves", "pauldrons", "cape"], "calm", 1.1),
    ("djinn_rosy", "Rosy Djinn", "Rosy Chaos Djinn",
     "Escaped from a lamp, an oven and one very long lecture. Has three wishes left and intends "
     "to spend them all on sweets and one good punch.",
     "Stretch Punch", "Vaporise", "gauntlets", "FLAME", "nova", "brute",
     1.14, 148, 15, 6.8, 12, 1.0, 2500,
     ("#f2c0cc", "#f08aa8", "#f8dce6", "#c86a8a", "#f2e6ee", "#a86a88", "#fff6fa", "#e8c070"),
     ["cap", "blunt", "short"], ["tabard", "trousers", "boots", "cape", "gloves", "belt"], "sleepy", 1.2),
    ("blitz_amber", "Amber Blitz", "Infinite Blitz",
     "Took a job guarding a laboratory, broke the laboratory, and was hired on the spot. Kicks "
     "first and reports afterwards, which is why they keep her.",
     "Endless Heel", "Disc Storm", "wind_gauntlets", "BRASS", "dash", "duelist",
     0.96, 118, 15, 9.4, 8, 1.0, 2100,
     ("#f2d0b0", "#f0d070", "#2a2620", "#f8e8b0", "#3a4a7a", "#1e2438", "#fdf8f0", "#c8a050"),
     ["cap", "bob", "sides"], ["jacket", "shirt_sleeves", "trousers", "cuffed_boots", "belt", "gloves"], "smug", 0.94),
    ("ranger_scarlet", "Scarlet Ranger", "Barrier Ranger",
     "Keeps the road, the bridge and the fence. The barrier is for other people, which he has "
     "explained twice and will explain again.",
     "Barrier Palm", "Warding Rush", "gauntlets", "GALE", "orbit", "brawler",
     1.0, 122, 14, 8.4, 10, 1.0, 2000,
     ("#e0b894", "#20242a", "#1a1e24", "#3a4048", "#2a4a6a", "#16202c", "#f0f4f8", "#a8b0b8"),
     ["cap", "bangs", "short"], ["tunic", "scarf", "trousers", "boots", "bracers", "gloves"], "calm", 1.0),
    ("hermit_shell", "Hermit of the Shell", "Turtle Hermit",
     "Has trained nine champions and outlived all of them. Sits on a shell he did not find and "
     "did not lose, and gives advice that is better than it sounds.",
     "Hundred Palm", "Maximum Wave", "gauntlets", "TIDE", "beam", "slinger",
     0.96, 116, 14, 6.6, 10, 1.0, 1800,
     ("#e8c8a8", "#f0f0ea", "#dcdcd2", "#f8f8f2", "#3a6a8a", "#1e3444", "#fdf7e8", "#a88a58"),
     ["cap", "short", "beard"], ["robe", "sash", "trousers", "boots", "cape"], "sleepy", 0.98),
    ("tri_eye_ascetic", "Tri-Eye Ascetic", "Tri-Eye Ascetic",
     "Sees one more thing than everyone else and has never once been grateful for it. Trains "
     "alone, on a hill, with a sash that matches nothing.",
     "Three Corners", "Tri-Beam Smash", "gauntlets", "LUMEN", "beam", "brute",
     1.04, 128, 15, 7.6, 10, 1.0, 2100,
     ("#e0b894", "#1e1e1e", "#0f0f0f", "#3a3a3a", "#3a6a3a", "#1e2e1e", "#f4f4ec", "#c8b070"),
     ["cap", "slick", "short"], ["tunic", "sash", "trousers", "boots", "bracers", "gloves"], "fierce", 1.02),
    ("timeskip_haith", "Haith", "Time-Skip Assassin",
     "Takes the contract, does the job, and is home before the contract was signed. Charges "
     "extra for the confusion, which is the only part anyone remembers.",
     "Skipped Strike", "No Moment At All", "gauntlets", "ECHO", "dash", "duelist",
     1.06, 126, 16, 8.4, 10, 1.0, 2800,
     ("#c8c0b8", "#3a3038", "#1a1620", "#5a4a58", "#4a2a3a", "#20141c", "#f0ece8", "#b0a8a0"),
     ["cap", "slick", "short"], ["coat", "high_collar", "trousers", "boots", "gloves", "belt"], "calm", 1.04),
    ("crimson_justice", "Crimson Justice", "Crimson Justice Titan",
     "Was told the truth is a straight line. Walks it, punches along it, and has broken every "
     "wall that disagreed.",
     "Glare Impact", "Power Impact", "gauntlets", "FLAME", "nova", "brute",
     1.2, 150, 18, 7.0, 12, 1.0, 2900,
     ("#d8b8a0", "#2a1a1a", "#141010", "#4a2020", "#8a1e1e", "#2e0f0f", "#f8ecdc", "#c8a058"),
     ["cap", "crest", "short"], ["armor", "lamellar", "trousers", "greaves", "pauldrons", "belt"], "fierce", 1.3),
    ("fusion_paragon", "Fusion Paragon", "Potara Paragon",
     "Two fighters who agreed on one thing: which of them should be the face. The answer was "
     "neither, and the result wears an earring on each side.",
     "Stardust Breaker", "Paragon Nova", "gauntlets", "LUMEN", "beam", "duelist",
     1.02, 140, 18, 9.0, 10, 1.0, 3400,
     ("#f0cba8", "#2a2620", "#161310", "#4a4038", "#3a4a8a", "#1c2440", "#f8f4ec", "#e0c060"),
     ["cap", "flame", "sides"], ["vest", "trousers", "boots", "gloves", "belt", "circlet"], "smug", 1.02),

    # --- The Literature Club: four, each with her own weapon --------------------------------
    ("president_verse", "Verse", "President of Reality",
     "Edits the world the way other people edit a page: deletes a line, and the line was never "
     "there. Keeps the club open for the others, whatever the others have become.",
     "Code Quill", "Rewrite the Room", "staff", "INK", "nova", "slinger",
     0.98, 118, 15, 8.0, 9, 1.0, 3000,
     ("#f2cdb8", "#8a5a4a", "#5c3a2e", "#c88a6a", "#2f2a3a", "#1a1622", "#f6efe4", "#d8c0a0"),
     ["cap", "high_tail", "sides"], ["shirt_sleeves", "vest", "skirt", "stockings", "mary_janes", "neck_bow", "gloves"], "smug", 0.96),
    ("sunshine_ribbon", "Sunshine Ribbon", "Sunshine Ribbon",
     "Wakes up early to make sure everyone else wakes up at all. Her ribbon is the agreed signal "
     "for a good day, and she has never once had to use it twice.",
     "Radiant Flail", "Everyone Together", "chain_flail", "LUMEN", "tether", "brawler",
     0.96, 120, 14, 8.2, 9, 1.0, 1900,
     ("#f2cfc0", "#e8a0a8", "#c87a86", "#f6c8c8", "#3a3550", "#1e1b2c", "#fdf4ee", "#e8b0b8"),
     ["cap", "bangs", "ponytail"], ["shirt_sleeves", "vest", "skirt", "stockings", "mary_janes", "neck_bow"], "sleepy", 0.94),
    ("amethyst_edge", "Amethyst Edge", "Amethyst Blade",
     "Reads the last page first, which is why nobody lends her books. Carries two knives and a "
     "poem she will not finish, and defends both equally.",
     "Twin Chapter", "Last Page First", "twin_blades", "INK", "dash", "duelist",
     0.98, 122, 15, 8.0, 9, 1.0, 2200,
     ("#f0ccb8", "#4a2f5a", "#3a2248", "#8a5aa8", "#2a2236", "#171420", "#f2ecf8", "#b8a0c8"),
     ["cap", "long", "parted"], ["shirt_sleeves", "vest", "skirt", "stockings", "mary_janes", "neck_bow"], "calm", 0.98),
    ("sugar_rush", "Sugar Rush", "Sugar Rush Striker",
     "Small, loud, and first to the fight. Bakes for everyone and then argues about the recipe, "
     "which is the closest this club gets to a war council.",
     "Frosting Fist", "Second Helping", "gauntlets", "FLAME", "quake", "brawler",
     0.9, 116, 14, 8.6, 8, 1.0, 1700,
     ("#f6d2c0", "#f08ab0", "#c86488", "#f8c0d8", "#3a3550", "#1e1b2c", "#fff2f8", "#e8a0c0"),
     ["cap", "twin_tails", "bangs"], ["shirt_sleeves", "vest", "skirt", "stockings", "mary_janes", "neck_bow", "gloves"], "fierce", 0.9),

    # --- The Turnabout Court: eight advocates with unusual hobbies -------------------------
    ("turnabout_dove", "Dove", "Turnabout Defender",
     "Has never lost a case he believed in and never won one he did not. His objection has cracked "
     "a courtroom ceiling, three windows and one very surprised champion.",
     "Objection Wave", "Turnabout Verdict", "gauntlets", "LUMEN", "quake", "brawler",
     1.0, 126, 15, 8.6, 10, 1.0, 2400,
     ("#f0c8a8", "#22202a", "#1a1822", "#3a3644", "#2a3a6a", "#141c30", "#f4f6fa", "#c8b070"),
     ["cap", "spikes", "short"], ["jacket", "shirt_sleeves", "trousers", "boots", "belt", "neck_bow"], "fierce", 1.0),
    ("kurain_medium", "Kurain Medium", "Kurain Spirit Medium",
     "Talks to people who have already said their piece, and charges them nothing for it. Keeps "
     "her staff where a lawyer keeps his briefcase, which is everywhere.",
     "Magatama Chorus", "Spirit Channel", "staff", "ECHO", "orbit", "slinger",
     0.96, 114, 14, 8.0, 8, 1.0, 2000,
     ("#f2d0b0", "#2a2230", "#1a1420", "#4a3a50", "#5a2f4a", "#241522", "#f8f0f4", "#b8a078"),
     ["cap", "bun", "parted"], ["robe", "sash", "trousers", "boots", "gloves", "neck_bow"], "calm", 0.96),
    ("prodigy_lash", "Prodigy Lash", "Perfectionist Prodigy",
     "Was the youngest to ever pass and has been correcting that sentence ever since. Her whip is "
     "for the record: everything she says is on it.",
     "Precision Lash", "The Record Corrected", "chain_flail", "GLASS", "dash", "duelist",
     1.0, 120, 16, 8.8, 9, 1.0, 2500,
     ("#f4d8c0", "#b8c8d8", "#7a8fa0", "#dce8f0", "#22365a", "#141f30", "#ffffff", "#c0c8d0"),
     ["cap", "bob", "blunt"], ["coat", "high_collar", "trousers", "boots", "gloves", "neck_bow"], "smug", 1.0),
    ("mood_analyst", "Mood Analyst", "Mood Matrix Analyst",
     "Hears the feeling under the sentence and writes it down in a colour. Her visor has never "
     "been wrong, except about herself, which it refuses to discuss.",
     "Sonar Pulse", "Mood Matrix", "pistols", "ECHO", "rain", "slinger",
     0.98, 116, 15, 8.6, 8, 1.0, 2300,
     ("#f6d2b0", "#d88a4a", "#a05a28", "#f0b070", "#e8c83a", "#2a2530", "#fff8e8", "#d0a040"),
     ["cap", "high_tail", "sides"], ["jacket", "shirt_sleeves", "skirt", "boots", "visor", "gloves"], "calm", 0.96),
    ("chords_steel", "Chords of Steel", "Chords of Steel",
     "Practises his voice in the stairwell because the stairwell complains less than the office. "
     "When he shouts, the room agrees with him.",
     "Sonic Fists", "Courtroom Crescendo", "gauntlets", "BRASS", "quake", "brawler",
     1.0, 122, 15, 8.4, 9, 1.0, 2100,
     ("#ecc6a4", "#2a2422", "#1a1614", "#40382f", "#8a2f3a", "#2a1418", "#fdf2e4", "#c8a050"),
     ["cap", "spikes", "sides"], ["vest", "shirt_sleeves", "trousers", "boots", "belt", "bracers"], "fierce", 1.0),
    ("trick_deck", "Trick Deck", "Wonderland Illusionist",
     "Pulls a verdict out of a hat and then apologises to the hat. Nobody has ever worked out "
     "which of her cards is real, including her.",
     "Trick Cards", "Nothing Up My Sleeve", "cards", "GLASS", "rain", "slinger",
     0.94, 112, 15, 9.0, 7, 1.0, 2200,
     ("#f6d4bc", "#5a3a6a", "#3a2450", "#8a6aa8", "#3a2f6a", "#1c1838", "#eef2ff", "#d8c070"),
     ["cap", "twin_tails", "bangs"], ["coat", "skirt", "stockings", "mary_janes", "top_hat", "cape", "gloves"], "smug", 0.92),
    ("forensic_sky", "Forensic Sky", "Forensic Alchemist",
     "Tests everything twice, including the floor, which she has proven to be a floor. Keeps the "
     "lab coat white out of spite and the blaster charged out of habit.",
     "Luminescence Shot", "The Evidence Says So", "pistols", "LUMEN", "beam", "slinger",
     1.0, 118, 15, 8.4, 8, 1.0, 2300,
     ("#f0c8a8", "#5a3a2a", "#3a2418", "#8a5a3a", "#f0f0f0", "#2a2a30", "#fdfdff", "#d8a0b0"),
     ["cap", "ponytail", "bangs"], ["coat", "shirt_sleeves", "skirt", "boots", "gloves", "visor"], "calm", 0.98),
    ("crimson_cravat", "Crimson Cravat", "Crimson Prosecutor",
     "Proves the truth with a rapier and a spreadsheet, in that order. His cravat has been "
     "described as evidence, and he has not objected.",
     "Truth Rapier", "The Prosecution Rests", "rapier_flintlock", "BRASS", "dash", "duelist",
     1.02, 124, 16, 8.6, 10, 1.0, 2700,
     ("#f4d8c0", "#8a8f9a", "#5a5f6a", "#c8cdd8", "#6a1f2a", "#2a1018", "#f6f2f8", "#c8c0b0"),
     ["cap", "slick", "parted"], ["coat", "high_collar", "trousers", "boots", "gloves", "neck_bow", "scabbard"], "smug", 1.0),
]


def colour(hexcode):
    h = hexcode.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return "Color(%.4g, %.4g, %.4g, 1)" % (r, g, b)


def strings(items):
    return "PackedStringArray(%s)" % ", ".join('"%s"' % i for i in items)


def quoted(text):
    return '"%s"' % text.replace('"', '\\"')


def write_character(entry, chapter, faction):
    (cid, name, title, bio, art, ultimate_title, weapon, element, ultimate, behaviour,
     scale, health, power, speed, defence, flare, price, colours, hair, outfit, mood, build) = entry
    skin, eyes, hair_color, hair_tip, main, second, accent, metal = colours
    body = CHAR_HEAD
    body += "skin = %s\n" % colour(skin)
    body += "eyes = %s\n" % colour(eyes)
    body += "hair_color = %s\n" % colour(hair_color)
    body += "hair_tip = %s\n" % colour(hair_tip)
    body += "main = %s\n" % colour(main)
    body += "second = %s\n" % colour(second)
    body += "accent = %s\n" % colour(accent)
    body += "metal = %s\n" % colour(metal)
    body += "hair = %s\n" % strings(hair)
    body += "outfit = %s\n" % strings(outfit)
    body += 'mood = &"%s"\n' % mood
    body += "build = %s\n" % build
    body += '\n[resource]\nscript = ExtResource("1")\n'
    body += 'id = &"%s"\n' % cid
    body += "display_name = %s\n" % quoted(name)
    body += "title = %s\n" % quoted(title)
    body += "bio = %s\n" % quoted(bio)
    body += "art = %s\n" % quoted(art)
    body += "ultimate_title = %s\n" % quoted(ultimate_title)
    body += "chapter = %d\n" % chapter
    body += "faction = %s\n" % quoted(faction)
    body += "role = 0\n"
    body += "behaviour = %d\n" % BEHAVIOUR[behaviour]
    body += "element = %d\n" % ELEMENT[element]
    body += "ultimate = %d\n" % ULTIMATE[ultimate]
    body += "patterns = PackedStringArray()\n"
    body += "scale = %s\n" % scale
    body += "health = %s\n" % float(health)
    body += "power = %s\n" % float(power)
    body += "speed = %s\n" % float(speed)
    body += "defense = %s\n" % float(defence)
    body += "flare = %s\n" % float(flare)
    body += "price = %d\n" % price
    body += "portrait = -1\n"
    body += 'look = SubResource("look")\n'
    body += 'weapon_model = &"%s"\n' % weapon
    return body


def chapter_of(index):
    """Spread the newcomers across the Nights so every saga has some."""
    return [3, 7, 11, 14, 18, 21, 25, 29][index % 8]


def faction_of(index):
    if index < 19:
        return DOJO
    if index < 23:
        return CLUB
    return COURT


def patch_manifest(ids):
    path = os.path.join(ROOT, "data", "roster.tres")
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    added = 0
    for cid in ids:
        tag = "c_%s" % cid
        if 'id="%s"' % tag in text:
            continue
        line = '[ext_resource type="Resource" path="res://data/characters/%s.tres" id="%s"]\n' % (cid, tag)
        text = text.replace("\n[resource]\n", "\n" + line + "\n[resource]\n", 1)
        text = text.replace(
            'characters = Array[ExtResource("cd")]([', 'characters = Array[ExtResource("cd")]([ExtResource("%s"), ' % tag, 1)
        added += 1
    if added:
        steps = int(re.search(r"load_steps=(\d+)", text).group(1))
        text = re.sub(r"load_steps=\d+", "load_steps=%d" % (steps + added), text, count=1)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)
    return added


def main():
    made = []
    for index, entry in enumerate(RESONATORS):
        cid = entry[0]
        path = os.path.join(ROOT, "data", "characters", "%s.tres" % cid)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(write_character(entry, chapter_of(index), faction_of(index)))
        made.append(cid)
    added = patch_manifest(made)
    print("wrote %d fighters, hung %d new ones in the manifest" % (len(made), added))


if __name__ == "__main__":
    main()
