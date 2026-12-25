#!/usr/bin/env python3
"""Writes Nights 17-32 and their rivals and champions as .tres resources.

Run from the repository root:  python3 tools/make_last_lantern.py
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

CHAPTER_HEAD = """[gd_resource type="Resource" script_class="ChapterData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/core/chapter_data.gd" id="1"]

[resource]
script = ExtResource("1")
"""

ELEMENT = {"FLAME": 0, "STORM": 1, "STONE": 2, "FROST": 3, "TIDE": 4, "GALE": 5,
           "THORN": 6, "INK": 7, "GLASS": 8, "BRASS": 9, "SPORE": 10, "ECHO": 11,
           "LUMEN": 12, "VOID": 13}
ULTIMATE = {"orbit": 0, "quake": 1, "dash": 2, "beam": 3, "rain": 4, "wyrm": 5, "nova": 6, "tether": 7}
BEHAVIOUR = {"brawler": 0, "slinger": 1, "brute": 2, "duelist": 3, "boss": 4}


def colour(hexcode):
    h = hexcode.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return "Color(%.4g, %.4g, %.4g, 1)" % (r, g, b)


def strings(items):
    return "PackedStringArray(%s)" % ", ".join('"%s"' % i for i in items)


# --- The cast -----------------------------------------------------------------
# id, name, title, bio, art, ultimate title, weapon, element, ultimate, behaviour,
# patterns, scale, health, power, speed, defence, flare, price, portrait, colours, hair, outfit, mood, build
RIVALS = [
    ("clerk_verity", "Verity Quill", "Second Clerk of the Ash Census",
     "She counts what the dark has taken and writes it down twice. Nobody has ever been counted back in.",
     "Red Tape", "Closing Time", "cards", "INK", "rain", "slinger", [], 1.0, 108, 12, 7.6, 8, 1.0, 1500, 3,
     ("#d9c9a8", "#8f9ad6", "#3a3550", "#6f6aa8", "#39405e", "#1b1d2c", "#efe6cf", "#b8a273"),
     ["cap", "parted", "short"], ["coat", "trousers", "belt", "cuffed_boots", "gloves", "high_collar"], "calm", 0.95),
    ("mill_sarsen", "Mill Sarsen", "Pruner of the Glass Orchard",
     "Her shears are for boughs, she says, and everything in the orchard is a bough.",
     "Green Pruning", "Sap and Splinters", "twin_blades", "GLASS", "dash", "duelist", [], 1.0, 110, 13, 7.8, 8, 1.0, 1600, 10,
     ("#e2c3a6", "#9fe0b6", "#7a4a2c", "#c9efb8", "#2f6b4a", "#173a29", "#eef7ee", "#a9c8b6"),
     ["cap", "sweep", "sides", "wavy"], ["tunic", "apron", "trousers", "boots", "bracers", "thigh_straps"], "fierce", 1.0),
    ("cinder_bell", "Cinder Bell", "Bellows Boy of the Hush Foundry",
     "He has stoked the same forge since the sun went out and has never once been allowed to name it.",
     "Tongs and Iron", "Stoke the Dark", "hammer", "FLAME", "quake", "brute", [], 1.0, 116, 14, 6.4, 10, 1.0, 1700, 17,
     ("#b98a63", "#ff9b52", "#241a14", "#7a3a20", "#8a4522", "#2a1a13", "#e8cdb0", "#7d6b5f"),
     ["cap", "blunt", "short", "beard"], ["tunic", "trousers", "apron", "boots", "gloves", "bracers", "utility_belt"], "fierce", 1.15),
    ("whip_cartwright", "Whip Cartwright", "Driver of the Coffin Races",
     "Eight coffins, one whip, no rules about who is inside them.",
     "Long Lash", "Photo Finish", "chain_flail", "STONE", "tether", "brawler", [], 1.0, 114, 13, 7.2, 9, 1.0, 1800, 24,
     ("#c99a72", "#c98a4b", "#2a1c18", "#8a3a2a", "#4a2a22", "#1e1410", "#f0dcc0", "#8e6a44"),
     ["cap", "sweep", "short"], ["coat", "trousers", "boots", "belt", "gloves", "shoulder_cape"], "smug", 1.05),
    ("chorister_neap", "Neap", "Third Voice of the Salt Choir",
     "Sings low enough that the water listens. It has been listening for a very long time.",
     "Low Tide", "Undertow", "fan", "TIDE", "beam", "slinger", [], 1.0, 112, 12.5, 7.4, 8, 1.1, 1900, 13,
     ("#cfe0dd", "#8fe6dd", "#2c5560", "#a8e6de", "#17555e", "#0c2b33", "#f2fbfa", "#9db9bb"),
     ["cap", "parted", "long"], ["gown", "sleeves", "belt", "gloves", "neck_bow"], "sleepy", 0.95),
    ("errand_of_ash", "Errand of Ash", "Courier of the Unwritten",
     "Carries letters to people who no longer exist, and delivers them by hand.",
     "Dead Letter", "Return to Sender", "rifle", "GALE", "beam", "slinger", [], 1.0, 108, 13, 8.0, 7, 1.0, 2000, 29,
     ("#d8cdb6", "#b9d8e8", "#cbb894", "#f0e6c8", "#6b5c44", "#2a251c", "#f7f0dd", "#a89a76"),
     ["cap", "bangs", "ponytail"], ["tunic", "trousers", "boots", "belt", "scarf", "hood", "gloves"], "calm", 0.95),
    ("wick_lad", "Wick Lad", "Lamp Boy of the Moth Furnace",
     "Keeps the furnace fed on moths. He is paid in light and spends it all on sweets.",
     "Short Fuse", "Snuffed Out", "lantern", "FLAME", "orbit", "brawler", [], 1.0, 110, 12, 8.2, 8, 1.0, 2100, 7,
     ("#e8c09a", "#ffb469", "#8a4a20", "#d99a52", "#a8451f", "#2c160c", "#ffe9c4", "#b8863f"),
     ["cap", "spikes", "short"], ["tunic", "trousers", "boots", "utility_belt", "mask", "gloves"], "smug", 0.9),
    ("sentry_tern", "Sentry Tern", "Keeper of the Ninth Gate",
     "Has held the gate for nine hundred nights. Has never once asked what is on the other side.",
     "Gate Duty", "Ninth Toll", "spear", "LUMEN", "dash", "duelist", [], 1.0, 116, 13, 7.0, 10, 1.0, 2200, 34,
     ("#e6cba8", "#ffe9a8", "#5a4a34", "#d8c08a", "#7a6b45", "#2b2618", "#fdf6e2", "#c9b071"),
     ["cap", "blunt", "short"], ["armor", "trousers", "greaves", "pauldrons", "bracers", "belt", "cape"], "calm", 1.1),
    ("cook_marlow", "Marlow", "Field Cook of the Lantern Fields",
     "Feeds an army that does not eat, in a field that grows nothing but glass.",
     "Stew and Steel", "Last Order", "halberd", "LUMEN", "quake", "brute", [], 1.0, 120, 13.5, 6.6, 10, 1.0, 2300, 21,
     ("#d9ac86", "#ffe2a0", "#3a2a1e", "#c8a86a", "#5c6b3a", "#22281a", "#f5ecd4", "#9a8b5c"),
     ["cap", "bun", "short"], ["apron", "tunic", "trousers", "boots", "gloves", "belt", "utility_belt"], "calm", 1.1),
    ("ringer_asp", "Asp", "Under-bell of the Drowned Belfry",
     "Pulls the rope that drowns the harbour. Considers it a public service.",
     "Bell Pull", "Full Peal", "staff", "ECHO", "nova", "slinger", [], 1.0, 112, 13, 7.2, 8, 1.1, 2400, 18,
     ("#c9d6cf", "#a8e6d4", "#2a3a38", "#8aa89a", "#2f5c54", "#152825", "#eefaf5", "#8fb0a4"),
     ["cap", "parted", "blunt", "short"], ["robe", "sleeves", "belt", "boots", "scarf"], "sleepy", 1.0),
    ("hollis", "Hollis", "Post Runner of the Ivory Post",
     "Runs the last route, between towers that no longer answer.",
     "Special Delivery", "Postage Due", "pistols", "GALE", "rain", "slinger", [], 1.0, 110, 13.5, 8.4, 7, 1.0, 2500, 26,
     ("#e0b893", "#c8e6f5", "#4a3524", "#a8cbe0", "#b8b0a0", "#4a2a2a", "#fbf7ef", "#b0a68a"),
     ["cap", "sweep", "ponytail"], ["coat", "trousers", "cuffed_boots", "gloves", "utility_belt", "scarf", "epaulettes"], "fierce", 0.95),
    ("knight_brann", "Brann of Cinders", "Knight of the Crown of Cinders",
     "Swore to guard a crown that burned away, and keeps the oath anyway.",
     "Oath of Ash", "Cinder Charge", "greatsword", "VOID", "wyrm", "brute", [], 1.05, 124, 14, 6.6, 11, 1.0, 2600, 39,
     ("#b89a86", "#ff8f8f", "#2a2020", "#8a5a5a", "#4a3a42", "#1c1418", "#e8ded6", "#9a8f92"),
     ["cap", "blunt", "short"], ["armor", "trousers", "greaves", "pauldrons", "bracers", "cape", "belt"], "fierce", 1.15),
    ("cogwright_pell", "Pell", "Cogwright of the Clockwork Sun",
     "Builds the false sun one gear at a time. Has not seen daylight, and does not miss it.",
     "Gear Tooth", "Winding Down", "gauntlets", "BRASS", "quake", "brawler", [], 1.0, 114, 13, 7.6, 9, 1.0, 2700, 32,
     ("#d9b48c", "#ffd894", "#5a4028", "#e8c88a", "#8a6a2c", "#2e2418", "#fff3d9", "#d9b45c"),
     ["cap", "parted", "topknot"], ["tunic", "trousers", "boots", "bracers", "utility_belt", "belt"], "smug", 1.0),
    ("undersecretary_pale", "Undersecretary Pale", "Shadow of the Parliament",
     "Speaks for whoever is not in the room, which lately is everybody.",
     "Point of Order", "Motion Carried", "mirror", "VOID", "tether", "slinger", [], 1.0, 112, 13, 7.4, 8, 1.1, 2800, 31,
     ("#dcc9c9", "#e0b8ff", "#2a2430", "#a88ac8", "#3a2c4a", "#171320", "#efe6f5", "#9a8fb0"),
     ["cap", "parted", "short"], ["robe", "high_collar", "belt", "gloves", "cape"], "smug", 1.0),
    ("fen_ob", "Fen Ob", "Last Lamplighter of the Fens",
     "Still walks his round with a lamp that went out years ago, because the round is the point.",
     "Round of Lights", "Lamp Out", "lantern", "THORN", "orbit", "duelist", [], 1.0, 116, 13, 7.8, 9, 1.0, 2900, 22,
     ("#c9b49a", "#c8ffa0", "#4a3a2a", "#a8c86a", "#4a5c34", "#1e2416", "#f2f0d8", "#8f9a6a"),
     ["cap", "blunt", "short", "beard"], ["coat", "trousers", "boots", "belt", "gloves", "scarf", "hood"], "calm", 1.05),
    ("dawn_sile", "Sile", "Herald of the False Dawn",
     "Proclaims a sunrise that has not happened yet, in a voice people believe.",
     "Good News", "First Light", "bow", "LUMEN", "rain", "slinger", [], 1.0, 112, 13.5, 7.6, 8, 1.1, 3000, 40,
     ("#e8cba8", "#fff0a8", "#8a6a3a", "#ffe8b0", "#b8a06a", "#2e2a1e", "#fffaf0", "#d9c47a"),
     ["cap", "bangs", "long"], ["gown", "sleeves", "belt", "boots", "neck_bow", "tiara"], "smug", 0.95),
]

CHAMPIONS = [
    ("the_tallyman", "The Tallyman", "Keeper of the Ash Census",
     "He counts the dark one lantern at a time and files each loss under a night that never ends. He offered the last sun a place in his ledger, and it accepted.",
     "Audit", "Balance Due", "staff", "INK", "nova", "boss", ["summon", "slam"], 1.35, 156, 15, 6.2, 20, 1.0, 4200, 43,
     ("#cfc3ab", "#9a8fe0", "#221e30", "#6a62a8", "#31304a", "#141420", "#f0e8d4", "#a4967a"),
     ["cap", "parted", "long", "beard"], ["robe", "high_collar", "belt", "gloves", "cape"], "smug", 1.1),
    ("graftmother_yew", "Graftmother Yew", "Matron of the Glass Orchard",
     "She grafts the dead back onto the living, and is always disappointed in the result. The orchard is her opinion, made visible.",
     "Grafting Day", "Orchard of Kings", "scythe", "GLASS", "wyrm", "boss", ["ring", "summon"], 1.4, 160, 15.5, 6.0, 21, 1.0, 4400, 44,
     ("#d8c4a8", "#a8e8c0", "#3a4a2c", "#c0e8b0", "#2c5c3c", "#14281c", "#f0f8ec", "#9ac0a0"),
     ["cap", "braid", "crest"], ["gown", "apron", "sleeves", "belt", "boots", "gloves", "horns"], "fierce", 1.15),
    ("foreman_bellows", "Foreman Bellows", "Master of the Hush Foundry",
     "Every weapon in this story was hammered out in his foundry, and he has been paid for none of them. He intends to collect.",
     "Hammer Down", "Final Pour", "hammer", "FLAME", "quake", "boss", ["slam", "ring"], 1.42, 168, 16, 5.8, 23, 1.0, 4600, 45,
     ("#b08a66", "#ff9040", "#20180f", "#7a3a18", "#9a4a20", "#241610", "#e8d2b4", "#6f5f52"),
     ["cap", "blunt", "short", "beard"], ["armor", "apron", "trousers", "greaves", "bracers", "belt", "pauldrons"], "fierce", 1.3),
    ("charioteer_vex", "Charioteer Vex", "Winner of the Coffin Races",
     "Has won every race since the sky closed, because the other drivers are in the coffins. She is very fast and very bored.",
     "Lap of Honour", "Dead Heat", "lance", "STONE", "dash", "boss", ["charge", "ring"], 1.32, 158, 15.5, 7.4, 19, 1.0, 4800, 46,
     ("#cf9f7a", "#e0b050", "#241a14", "#9a4a2a", "#5a2a30", "#1a1016", "#f2ddc4", "#b08a44"),
     ["cap", "ponytail", "crest"], ["coat_tails", "sleeves", "trousers", "cuffed_boots", "belt", "shoulder_cape", "epaulettes"], "smug", 1.05),
    ("choirmaster_brine", "Choirmaster Brine", "Voice of the Salt Choir",
     "She taught the tide to sing in the drowned theatre, and the tide has not stopped since. She wants one more voice in the choir.",
     "Hymn of Salt", "Choral Drowning", "fan", "TIDE", "beam", "boss", ["volley", "ring"], 1.34, 154, 15, 6.6, 20, 1.1, 5000, 47,
     ("#cde0dd", "#8ff0e4", "#20484f", "#a8ece0", "#164850", "#0a2429", "#f4fffd", "#9db6b8"),
     ["cap", "wavy", "long"], ["gown", "sleeves", "gloves", "neck_bow", "belt", "crown"], "sleepy", 1.05),
    ("the_unwritten", "The Unwritten", "Errand of the Paper Wastes",
     "A page nobody finished. It walks the wastes looking for an author, and drafts passers-by in the meantime.",
     "First Draft", "Struck Through", "rifle", "GALE", "beam", "boss", ["volley", "hunt"], 1.36, 152, 15, 7.0, 18, 1.1, 5200, 48,
     ("#d8cbb4", "#c8d8f0", "#a89070", "#eae0c4", "#6a5a44", "#262018", "#f8f2e2", "#a89a7a"),
     ["cap", "blunt", "long", "crest"], ["tattered_coat", "trousers", "boots", "gloves", "scarf", "hood"], "calm", 1.0),
    ("ember_mother_siskin", "Ember-Mother Siskin", "Keeper of the Moth Furnace",
     "She keeps the furnace alive on wings and old paper, and calls every moth in the dark her child. There are a great many children.",
     "Moth Light", "Furnace Heart", "lantern", "FLAME", "orbit", "boss", ["ring", "summon"], 1.33, 156, 15, 6.4, 20, 1.0, 5400, 49,
     ("#e0b48c", "#ffb060", "#5a2e14", "#e0a050", "#a04a1c", "#2a140c", "#ffe6c0", "#b87a38"),
     ["cap", "wavy", "bun"], ["gown", "sleeves", "apron", "gloves", "belt", "tiara"], "calm", 1.15),
    ("gatekeeper_nine", "Gatekeeper Nine", "Warden of the Ninth Gate",
     "Nine gates, nine wardens, eight of them broken. He stands in the ninth and has never let anything through, including the dawn.",
     "Ninth Gate", "Shut and Barred", "greatsword", "LUMEN", "quake", "boss", ["slam", "charge"], 1.45, 172, 16, 5.8, 24, 1.0, 5600, 50,
     ("#e8cba8", "#ffeaa0", "#4a3a26", "#dcc48e", "#8a7a4a", "#26221a", "#fff8e8", "#c4ac6e"),
     ["cap", "blunt", "short"], ["armor", "greaves", "pauldrons", "bracers", "belt", "cape", "crest_pauldron"], "calm", 1.3),
    ("fieldmarshal_wick", "Fieldmarshal Wick", "Commander of the Lantern Fields",
     "Commands the last army of the old world, ten thousand lamps that will not light. He still gives the orders and they still obey.",
     "Field Order", "General Advance", "lance", "LUMEN", "dash", "boss", ["charge", "volley"], 1.38, 164, 16, 6.8, 21, 1.0, 5800, 51,
     ("#d8ac88", "#ffd898", "#3a2a1c", "#c8a868", "#4c5c36", "#1e2418", "#f6eed8", "#a8946a"),
     ["cap", "sweep", "topknot"], ["coat", "coat_tails", "trousers", "cuffed_boots", "epaulettes", "belt", "shoulder_cape", "gloves"], "fierce", 1.15),
    ("bellringer_ossuary", "Bellringer Ossuary", "Bell of the Drowned Belfry",
     "He rang the harbour in and rang the sun out, and has been ringing ever since. The rope is his own hair.",
     "Tolling", "Nine for the Sun", "chain_flail", "ECHO", "nova", "boss", ["ring", "slam"], 1.34, 158, 15, 6.6, 20, 1.1, 6000, 52,
     ("#c0ccc4", "#a0e8d0", "#20302c", "#88a898", "#26544a", "#122420", "#eefaf2", "#8aa89c"),
     ["cap", "long", "blunt"], ["robe", "sleeves", "belt", "boots", "scarf", "hood"], "sleepy", 1.2),
    ("postmistress_rue", "Postmistress Rue", "Mistress of the Ivory Post",
     "Keeps the last post office open, on the last route, where every letter is addressed to someone who is not coming back.",
     "Return Address", "Postmarked", "pistols", "GALE", "rain", "boss", ["hunt", "volley"], 1.32, 154, 15.5, 7.2, 19, 1.0, 6200, 53,
     ("#e2bc9a", "#d0e8f8", "#4a3020", "#b8d4e8", "#b0a898", "#5a2a2e", "#fcf8f0", "#b8ac90"),
     ["cap", "bun", "bangs"], ["coat", "skirt", "trousers", "cuffed_boots", "gloves", "utility_belt", "epaulettes", "scarf"], "smug", 1.0),
    ("cinder_queen_mab", "Cinder Queen Mab", "Sovereign of the Crown of Cinders",
     "She ruled the court that burned first, and rose from it owning nothing but an opinion about the sun. The opinion is that there should be a new one, and that she should hold it.",
     "Queens Guard", "Crown of Cinders", "vorpal", "VOID", "wyrm", "boss", ["ring", "summon", "slam"], 1.4, 166, 16, 6.4, 22, 1.0, 6400, 54,
     ("#cba8a0", "#ff9090", "#2a1a1c", "#8a4a4a", "#42242e", "#160f14", "#ece0d8", "#9c8494"),
     ["cap", "wavy", "long", "crest"], ["gown", "sleeves", "gloves", "crown", "cape", "belt"], "smug", 1.15),
    ("regulator_auric", "Regulator Auric", "Regulator of the Clockwork Sun",
     "Sets the false sun's hours and has decided the dark is more efficient. He keeps excellent records of everything he has turned off.",
     "Set the Clock", "Gear Failure", "gauntlets", "BRASS", "quake", "boss", ["slam", "volley"], 1.36, 162, 16, 6.4, 22, 1.0, 6600, 55,
     ("#d8b48c", "#ffdca0", "#4a3624", "#e8ca90", "#8a6c30", "#2a2016", "#fff4dc", "#d8b45e"),
     ["cap", "parted", "short"], ["coat", "trousers", "greaves", "bracers", "belt", "utility_belt", "epaulettes"], "calm", 1.2),
    ("speaker_umbrage", "Speaker Umbrage", "Speaker of the Shadow Parliament",
     "Speaks for the dark itself, which has, after all, the largest constituency. Every motion it has ever raised has passed unopposed.",
     "Motion of No Light", "Dissolution", "scythe", "VOID", "tether", "boss", ["summon", "ring"], 1.38, 164, 16, 6.6, 21, 1.1, 6800, 56,
     ("#d4c4c8", "#c8a8ff", "#241e2c", "#a890c0", "#352a44", "#13101c", "#efe8f8", "#948ca8"),
     ["cap", "parted", "long"], ["robe", "high_collar", "cape", "belt", "gloves", "crown"], "smug", 1.1),
    ("lamplighter_grim", "Lamplighter Grim", "The Last Lamplighter",
     "He kept every lamp in the city lit, alone, for years. When he finally ran out of oil he kept walking the round anyway, and the dark followed him politely.",
     "Long Round", "Lamp and Shadow", "lantern", "THORN", "orbit", "boss", ["hunt", "charge"], 1.34, 160, 15.5, 7.0, 20, 1.0, 7000, 57,
     ("#c8b098", "#b8f090", "#3a2e22", "#9cc070", "#44562e", "#1a2012", "#f0eeda", "#8a9468"),
     ["cap", "blunt", "short", "beard"], ["coat", "coat_tails", "trousers", "boots", "gloves", "scarf", "hood", "belt"], "calm", 1.15),
    ("the_false_sun", "The False Sun", "The Second Dawn",
     "The dark built a sun of its own out of every lamp it ever ate, and hung it where the old one used to be. It is warm. It is not light. It is very hungry, and it has been waiting for someone to come and see.",
     "Radiant Claim", "Eclipse by Daylight", "staff", "LUMEN", "rain", "boss", ["slam", "volley", "ring", "summon"], 1.5, 190, 17, 6.2, 25, 1.2, 12000, 58,
     ("#f0dcb4", "#fff4c0", "#6a5230", "#ffe8a8", "#c8a860", "#3a2e1a", "#fffdf4", "#e0c878"),
     ["cap", "long", "crest"], ["gown", "robe", "sleeves", "high_collar", "crown", "cape", "belt", "gloves"], "calm", 1.35),
]

NIGHTS = [
    (17, "The Ash Census", "The dark stopped taking and started counting. Every lamp is now a line in a ledger, and you are in arrears.",
     "SHELVES", 8, ("#4a4252", "#c8a04a", "#0c0c18", "#2c2a3e", "#d8c090"), ["books", "jar", "books"], "INK", 7.0,
     ["blot", "inkpot_gunner"], "clerk_verity", "the_tallyman", "", 1430),
    (18, "The Glass Orchard", "Nothing grows here but glass, and the orchard has opinions about trespassers.",
     "ORCHARD", 6, ("#2c4a3a", "#a8d8a0", "#08160f", "#22402e", "#c8f0c0"), ["shroom", "jar", "crystal"], "GLASS", 6.8,
     ["shard_beetle", "lens_caster"], "mill_sarsen", "graftmother_yew", "", 1500),
    (19, "The Hush Foundry", "Every blade in this war came out of one furnace, and the forge is still open for commissions.",
     "FURNACES", 6, ("#3a2a24", "#e08a3a", "#14090a", "#3e1e14", "#ffb070"), ["barrel", "crystal", "crate"], "FLAME", 6.5,
     ["slag_giant", "coal_hauler"], "cinder_bell", "foreman_bellows", "", 1570),
    (20, "The Coffin Races", "A race track with one rule: finish. The crowd has been waiting a long time for somebody who can run.",
     "BIG_TOP", 32, ("#3c2a44", "#d8a050", "#100818", "#3a2038", "#ffd090"), ["drum", "crate", "barrel"], "STORM", 6.2,
     ["tumbler", "knife_juggler"], "whip_cartwright", "charioteer_vex", "big_ottoline", 1640),
    (21, "The Salt Choir", "The tide learned to sing in a drowned theatre and has not stopped. There is room for one more voice.",
     "CURTAINS", 32, ("#28424a", "#8fd8d0", "#06141a", "#1c3a44", "#a8f0e8"), ["drum", "crate", "lantern"], "TIDE", 6.0,
     ["chorus_drowner", "harpooner"], "chorister_neap", "choirmaster_brine", "", 1710),
    (22, "The Paper Wastes", "Loose pages of the Grimoire fall here without end. Something in the drift is reading them, and it is taking notes on you.",
     "PAPER_PEAKS", 4, ("#4a4234", "#d8c8a0", "#1a1610", "#3e3628", "#f0e6c8"), ["books", "books", "jar"], "GALE", 5.8,
     ["crease_guard", "pulp_bruiser"], "errand_of_ash", "the_unwritten", "", 1780),
    (23, "The Moth Furnace", "The moths came for the light and were put to work. The furnace is warm, and it is full of wings.",
     "MOTH_LAMPS", 16, ("#4a3020", "#e8a858", "#160a08", "#3e2214", "#ffc88a"), ["bell", "lantern", "jar"], "FLAME", 5.6,
     ["moth_archer", "dust_chorister"], "wick_lad", "ember_mother_siskin", "", 1850),
    (24, "The Ninth Gate", "Eight gates are broken and one is not. Whatever the census is building, it is behind the ninth.",
     "SPIRES", 4, ("#4a4432", "#e0c070", "#0a0a10", "#2e2a20", "#fff0b8"), ["statue", "bell", "crystal"], "LUMEN", 5.4,
     ["pale_acolyte", "silver_double"], "sentry_tern", "gatekeeper_nine", "marshal_kestra_vane", 1920),
    (25, "The Lantern Fields", "Ten thousand lamps stand in rows out here, every one of them out. Somebody keeps giving them orders.",
     "REEDS", 8, ("#38442c", "#c8b868", "#08100a", "#243018", "#e8e0a0"), ["statue", "jar", "lantern"], "LUMEN", 5.2,
     ["wax_footman", "wax_halberdier"], "cook_marlow", "fieldmarshal_wick", "", 1990),
    (26, "The Drowned Belfry", "The harbour bells are underwater and still ringing. The tide has been keeping time for something.",
     "MASTS", 6, ("#24444a", "#8fc8c0", "#04121a", "#183438", "#a8e0d8"), ["bell", "barrel", "crate"], "ECHO", 5.0,
     ["deck_comet", "drip"], "ringer_asp", "bellringer_ossuary", "", 2060),
    (27, "The Ivory Post", "The last post office, on the last route, where every letter is addressed to somebody who is not coming back.",
     "KITES", 4, ("#4a4640", "#d8c8b0", "#14120f", "#3a3630", "#f5eee0"), ["crate", "drum", "lantern"], "GALE", 4.9,
     ["signal_flagger", "kite_trooper"], "hollis", "postmistress_rue", "", 2130),
    (28, "The Crown of Cinders", "The old court burned first and has been rebuilding itself out of what was left ever since.",
     "CANDLES", 16, ("#3a3038", "#c87878", "#0e0810", "#2e2028", "#ffb0b0"), ["statue", "jar", "lantern"], "VOID", 4.8,
     ["gloamer", "umbral_hulk"], "knight_brann", "cinder_queen_mab", "the_snuffer_king", 2200),
    (29, "The Clockwork Sun", "They are building a second sun a gear at a time, and one man sets its hours.",
     "FURNACES", 8, ("#4a3e28", "#e8c070", "#12100a", "#382e1c", "#ffe0a0"), ["crystal", "barrel", "crate"], "BRASS", 4.7,
     ["scrap_picker", "rust_reaper"], "cogwright_pell", "regulator_auric", "", 2270),
    (30, "The Shadow Parliament", "The dark has organised. It has a speaker, a whip and a motion on the table with your name on it.",
     "MIRRORS", 8, ("#322a40", "#b0a0e0", "#0a0812", "#241e34", "#d8c8ff"), ["books", "statue", "crystal"], "VOID", 4.6,
     ["stagehand", "backbencher"], "undersecretary_pale", "speaker_umbrage", "", 2340),
    (31, "The Last Lamplighter", "One man still walks the round with a dead lamp, and the dark follows him politely, waiting for him to stop.",
     "REEDS", 6, ("#3a4030", "#b8d080", "#0a1008", "#28301c", "#e0f0a8"), ["lantern", "barrel", "statue"], "THORN", 4.5,
     ["bog_bailiff", "peat_hulk"], "fen_ob", "lamplighter_grim", "", 2410),
    (32, "The Second Dawn", "The dark hung a sun where the old one used to be. It is warm. It is not light. Go and look at it.",
     "ECLIPSE", 32, ("#4a4048", "#ffe08a", "#08060e", "#2e2028", "#fff4c0"), ["statue", "crystal", "lantern"], "LUMEN", 4.2,
     ["market_tough", "sporeling"], "dawn_sile", "the_false_sun", "mother_eclipse", 2600),
]

BACKDROP = ["STALLS", "ORCHARD", "CURTAINS", "PAPER_PEAKS", "SPIRES", "MOTH_LAMPS", "REEDS", "KITES",
            "FURNACES", "SHELVES", "MUSHROOMS", "BIG_TOP", "MIRRORS", "MASTS", "CANDLES", "ECLIPSE"]


def write_character(entry, chapter):
    (cid, name, title, bio, art, ultimate_title, weapon, element, ultimate, behaviour, patterns,
     scale, health, power, speed, defence, flare, price, portrait, colours, hair, outfit, mood, build) = entry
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
    body += "\n[resource]\nscript = ExtResource(\"1\")\n"
    body += 'id = &"%s"\n' % cid
    body += "display_name = %s\n" % _q(name)
    body += "title = %s\n" % _q(title)
    body += "bio = %s\n" % _q(bio)
    body += "art = %s\n" % _q(art)
    body += "ultimate_title = %s\n" % _q(ultimate_title)
    body += "chapter = %d\n" % chapter
    body += "faction = %s\n" % _q(FACTION_OF[chapter])
    body += "role = %d\n" % ROLE_OF[cid]
    body += "behaviour = %d\n" % BEHAVIOUR[behaviour]
    body += "element = %d\n" % ELEMENT[element]
    body += "ultimate = %d\n" % ULTIMATE[ultimate]
    body += "patterns = %s\n" % strings(patterns)
    body += "scale = %s\n" % scale
    body += "health = %s\n" % float(health)
    body += "power = %s\n" % float(power)
    body += "speed = %s\n" % float(speed)
    body += "defense = %s\n" % float(defence)
    body += "flare = %s\n" % float(flare)
    body += "price = %d\n" % price
    body += "portrait = %d\n" % portrait
    body += 'look = SubResource("look")\n'
    body += 'weapon_model = &"%s"\n' % weapon
    return body


def _q(text):
    return '"%s"' % text.replace('"', '\\"')


def write_chapter(night):
    (number, title, blurb, backdrop, sides, colours, props, hazard, interval,
     minions, rival, champion, twin, reward) = night
    floor_color, inlay, sky_top, sky_horizon, key = colours
    body = CHAPTER_HEAD
    body += "number = %d\n" % number
    body += "title = %s\n" % _q(title)
    body += "blurb = %s\n" % _q(blurb)
    body += "saga = 2\n"
    body += "backdrop = %d\n" % BACKDROP.index(backdrop)
    body += "floor_sides = %d\n" % sides
    body += "floor_color = %s\n" % colour(floor_color)
    body += "inlay_color = %s\n" % colour(inlay)
    body += "sky_top = %s\n" % colour(sky_top)
    body += "sky_horizon = %s\n" % colour(sky_horizon)
    body += "key_light = %s\n" % colour(key)
    body += "props = %s\n" % strings(props)
    body += "hazard = %d\n" % ELEMENT[hazard]
    body += "hazard_interval = %s\n" % float(interval)
    body += "minions = %s\n" % strings(minions)
    body += 'rival = &"%s"\n' % rival
    body += 'champion = &"%s"\n' % champion
    body += 'twin_champion = &"%s"\n' % twin if twin else ""
    body += "reward = %d\n" % reward
    return body


FACTION_OF = dict((n[0], n[1]) for n in [
    (17, "The Ash Census"), (18, "The Glasswrights"), (19, "The Hush Foundry"),
    (20, "The Coffin Races"), (21, "The Salt Choir"), (22, "The Unwritten"),
    (23, "The Moth Furnace"), (24, "The Ninth Gate"), (25, "The Lantern Fields"),
    (26, "The Drowned Belfry"), (27, "The Ivory Post"), (28, "The Crown of Cinders"),
    (29, "The Clockwork Sun"), (30, "The Shadow Parliament"), (31, "The Last Lamplighter"),
    (32, "The False Dawn"),
])

ROLE_OF = {}
for _night in NIGHTS:
    ROLE_OF[_night[10]] = 1
    ROLE_OF[_night[11]] = 2


def main():
    made = []
    for night in NIGHTS:
        number = night[0]
        path = os.path.join(ROOT, "data", "chapters", "night_%02d.tres" % number)
        open(path, "w").write(write_chapter(night))
        made.append("data/chapters/night_%02d.tres" % number)
    for entry in RIVALS + CHAMPIONS:
        cid = entry[0]
        chapter = next(n[0] for n in NIGHTS if n[10] == cid or n[11] == cid)
        path = os.path.join(ROOT, "data", "characters", "%s.tres" % cid)
        open(path, "w").write(write_character(entry, chapter))
        made.append("data/characters/%s.tres" % cid)
    print("wrote %d files" % len(made))


if __name__ == "__main__":
    main()
