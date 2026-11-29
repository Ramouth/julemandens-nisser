#!/usr/bin/env python3
"""
chapter_jul_story.py — the story of "Julemandens nisser": triggers and encounters for
the one map gen_chapter_jul.py draws (jul.1 Julenat), and data/campaign.json, which
holds this map only: "New game" starts it, and winning it finishes the campaign.

This docstring is the single source of the story. Keep it true when a beat changes.
All player-facing text is Danish. Play tells: three lines at most per beat, and the
next thing to do is never hidden.

THE QUESTION: where is Julemanden? One road answers it, west to east.

CAST (five speakers; art resolves a portrait as portrait.<name lowercased, spaces to _>)
    Alma              The hero, a nisse girl. HERO below is the one place her name lives.
    Gamle Nis         The old nisse at Nissehytten. Says what to do first, and that new
                      nisser come every week.
    Halmar            A julebuk who talks ("kun i julen"). Freed at the first fight.
    Grimlingekongen   The boss. Wears Julemandens sleigh bell round his neck.
    Julemanden        Locked in his own workshop; speaks only when he is freed. A speaker,
                      never a companion.

THREADS (the ending points back to the start)
    The star    Start: the star on the tree at Nissehytten has gone dark. Ending: it lights.
    The bell    Start: the sleigh bell has not rung. The overturned sleigh: the bell is torn
                off. The king wears it. Ending: it rings all the way home.
    The gifts   Dropped presents (pickups) lie along the road east: they show the way the
                grimlinger went, and they pay for recruits.

    The wand    Stjernetyvene carry Julemandens tryllestav, stolen from the workshop.
    Ice         Sneboldkastere want iskrystaller (the Crystal resource). Isgrotten grows
                them daily; two piles lie about. She cannot buy every thrower at once.

BEAT BY BEAT, and what the player must understand to act
    Start        The star is dark, Julemanden has not come home. Gamle Nis: ask in Nisseboet
                 (right beside you) and in Snefortet to the west; do not cross with too few.
                 Understand: recruit first; the way east is over the river.
    Granerne ved stien  Hidden, on the lower way to the meadow (the upper way misses it). Two
                 hexes before it Gamle Nis warns of a rustle in the firs; then they jump out.
    Vestengen    The open meadow west of home, two ways in, no visible fight. Snefortet stands
                 there: the throwers want ice crystals (quest "Iskrystaller": Isgrotten,
                 north of the meadow).
    Isvogterne   Guard the cave. Isgrotten captured: crystals every day; the quest closes.
    Kulsvierne   South of the meadow, a dead end: crystals, a gift, and Nissehuen.
    Stjernetyvene  North of the upper way: they carry the wand. Tryllestaven drops.
    Gavetyvene   The first fight, easy, in the trail north of the fork. Winning it frees the
                 julebukke: two join at once, and Halmar says the rest stand in Bukkestalden.
    The river    Two bridges, one is enough. Den gamle bro: the direct road, big grimlinger.
                 Isbroen, behind Bukkestalden: coal throwers; it lands on the long way.
                 Either won: the bridge quest closes and the quest names the two ways east.
    Vejskiltet   Says the choice out loud: Kløften, short, big grimlinger; Kuldyngen,
                 long, and someone calls for help.
    Kuldyngen    The long way: coal throwers; winning frees captive nisser, who join, and
                 drops Julemandens luffer; behind the guard, Julemandens purse.
    Den smalle kløft  The short way: store grimlinger. Gold, nothing more, and no beat of
                 its own: the sign has said what waits there.
    Isfiskerne   Optional: a dead end off the short way, at the frozen lake. They surround
                 Alma on the ice (said as she nears them, a "near" beat: no engage beat, so
                 the story does not send anyone there). Gold and ice crystals.
    Nisselejren  More nisser to recruit, where the two ways meet.
    Kanetyvene   Optional: the dead end south of Nisselejren, before the overturned sleigh.
                 Nearly all coal throwers. Winning frees Julemandens own sleigh goats.
    Værkstedsporten   The gate guard. Winning frees the workshop's own nisser. Behind it,
                 Bukkefolden: more julebukke to recruit.
    Gavepakkerne  The main path, early in the last leg, no fight: something rustles in the
                 firs, and it is the workshop's packing nisser, who hid there and join her.
    Grantyvene   Hidden, further along the same leg (every way to the workshop): it rustles
                 again, "and it does not sound like nisser"; the king's scouts jump out.
    Livvagterne  The king's guard in the last leg. Julemandens støvler drop.
    Grimlingekongen   Taunts at the engage, bell round his neck. Winning frees Julemanden:
                 he speaks, then the ending (the star lights, the bell rings).

ITEMS (data/items.json holds them; JUL_ITEMS below is their source, --write-items copies
them in). An item works only while worn: the player puts it on in the hero screen
("Alma og ting"); the engine then adds its bonus to every troop stack in battle.
The wand is the exception: carried is enough, it grants Stjerneskud ("grantsSpells").

BATTLEFIELDS (JUL_LAYOUTS below; --write-layouts copies them into data/combat_layouts.json):
each fight has its own board, and its stacks are listed in that board's zone order.
    Gavetyvene field (four small stacks)    Kulsvierne jul_kulbaal (throwers behind stakes)
    Isvogterne jul_grotte (the cave mouth)  Stjernetyvene jul_sneslette (open, wings)
    Den gamle bro jul_gamle_bro (3 wide)    Isbroen jul_isbro (2 wide, they act first)
    Isfiskerne jul_isen (surrounded)        Kuldyngen jul_kuldynge (coal heaps for cover)
    Den smalle kløft jul_kloeft (corridor, one big stack)   Kanetyvene field (throwers)
    Værkstedsporten jul_porten (a wall, one gate)   the hidden two: jul_granbaghold (flanks)
    Livvagterne jul_gaarden (stake fences)  Grimlingekongen jul_vaerksted (workbenches)

BALANCE: reasoned, not measured (wave 2 was written while the binaries were rebuilding).
Armies are nisse / julebuk / snebold_nisse. Wave 1's measurements (battle_sim, 200 battles,
with the unit stats of then) are the yardstick:
    14 grimlinger + 6 kulkastere + 2 store:  22/0/0 won 92%, 22/2/0 100%
    16 grimlinger + 8 kulkastere + 4 store:  22/2/6 won 99.5%, 20/1/4 67%, 14/3/0 0.5%
    6 store + 8 grimlinger:                  18/3/7 won 100%, 18/3/0 74%, 14/1/5 50%
    king (180 hp) + 4 store + 8 kulkastere:  20/6/7 won 99.5%, 18/4/7 85%, 14/3/6 7.5%
    Part 1 holds 12 nisse, 4 + 2 freed julebukke, 7 sneboldkastere: 1930 gold and 14 ice
    crystals for all of it. Gold before the river: 500 at the start + 1650 on the map.
    Crystals before the river: 6 in two piles (3 throwers), then 2 a day from Isgrotten.
    Expected at the river, after four fights: about 18/5/4.
    Den gamle bro (14 grimlinger in two bands, 4 kulkastere, 5 store) and Isbroen (12
    kulkastere, 14 grimlinger in two bands, 2 store): both above the second yardstick row
    in weight; 18/5/4 should win, 22/2/0 (never went west) should not.
    Expected at the king, with Nisselejren, Bukkefolden and the freed troops: about 24/3/5,
    more for a player who walks back for the second week.
    Weekly gold: Julemandens pengekiste (home) and Gavelageret (Nisselejren) are the
    engine's watermill kind of site: a fixed sum once a week for a visit (the amount is the
    engine's, AdventureSession::visitSite). Home is where the new nisser are fetched each
    week anyway. With them the bot routes win wider (seeds one to seven, both styles); a
    king made larger to compensate sent the hasty route wandering and losing, so the
    totals stay.
    Wave 2c split the same totals into more stacks and gave each a board; the three new
    fights (Isfiskerne, Kanetyvene) are guesses, as are the packing nisser who join on the
    last leg. A bot run retunes them.
    Grimlingekongen (180 hp, 12-18 damage) + 4 store + 8 kulkastere + 8 grimlinger: above
    the fourth row by the grimlinger; expect it close for 24/3/5 and safe for 28/5/8.
    The wand (10 damage to every enemy stack, once a battle) is worth about one and a half
    grimlinger or kulkastere per stack and a third of a stor grimling: five or six small
    grimlinger at the bridges and the king, i.e. roughly three nisser more.

Writes DIR/jul_1_julenat.triggers.json and .encounters.json, and campaign.json in the
data dir (default: the parent of DIR), then checks them against the map in DIR.

Usage:  python3 scripts/chapter_jul_story.py [--out DIR] [--data-out DIR] [--write-items] [--write-layouts]
        (run gen_chapter_jul.py first; scripts/chapter1_story.py runs this too, so
        verify.sh's drift stage regenerates and compares campaign.json through it)
"""
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import chapter1_story as ch1  # noqa: E402  (Story, say, the shared checks)
import gen_chapter_jul as jul  # noqa: E402  (object names, the land)
from chapter1_story import say  # noqa: E402

ROOT = ch1.ROOT

HERO = "Alma"                      # the hero's name: the one place it is written
OLD = "Gamle Nis"
GOAT = "Halmar"
KING = "Grimlingekongen"
SANTA = "Julemanden"
CAST = (HERO, OLD, GOAT, KING, SANTA)

MAP_ID, MAP_TITLE, LEVEL_CAP = "jul.1", "Julenat", 1
CHAPTER = {"id": "jul", "title": "Julemandens nisser"}

START_ARMY = [{"id": "nisse", "count": 10}]
START_GOLD = 500
FREED_GOATS = [{"id": "julebuk", "count": 2}]
FREED_NISSER = [{"id": "nisse", "count": 6}]
FREED_WORKSHOP = [{"id": "nisse", "count": 6}, {"id": "snebold_nisse", "count": 4}]
NEAR = 2                 # hexes: a "near" warning fires when a step ends this close
FREED_SLEIGH = [{"id": "julebuk", "count": 2}]   # Julemandens own sleigh goats, behind Kanetyvene
# Gavepakkerne: the workshop's packing nisser, hiding in the fir lane, join at a step. Six
# nisser are worth the gold the fight there used to pay (six times the Nisseboet price is
# about that), with no losses before Livvagterne: a modest lift, not a second gate.
FREED_PACKERS = [{"id": "nisse", "count": 6}]

# The gadgets. Source of the jul entries in data/items.json (python3 chapter_jul_story.py
# --write-items copies them in; the check fails if the file differs).
# Only "attack", "defense" and "speed" exist as item effects today (AdventureSession::
# equipmentBonus): each is added to every troop stack of the wearer's army in battle.
WAND, HAT, MITTENS, BOOTS = "tryllestav", "nissehue", "julemandens_luffer", "julemandens_stoevler"
JUL_ITEMS = [
    # The wand is carried, not worn: "grantsSpells" gives Stjerneskud while it is in the
    # backpack (it rests between casts, see data/spells.json).
    {"id": WAND, "name": "Tryllestaven", "slot": "weapon", "cursed": False,
     "description": "Julemandens tryllestav, stjålet fra værkstedet. Kaster stjerneskud over alle fjender i kamp. Den skal hvile et par runder mellem hvert skud.",
     "passiveEffects": [], "grantsSpells": ["stjerneskud"]},
    {"id": HAT, "name": "Nissehuen", "slot": "helm", "cursed": False,
     "description": "En gammel rød hue, der har været med til det meste. Alle dine tropper tåler lidt mere.",
     "passiveEffects": [{"stat": "defense", "amount": 1}]},
    {"id": MITTENS, "name": "Julemandens luffer", "slot": "trinket", "cursed": False,
     "description": "Store, varme og tunge som brosten. Alle dine tropper slår lidt hårdere.",
     "passiveEffects": [{"stat": "attack", "amount": 1}]},
    {"id": BOOTS, "name": "Julemandens støvler", "slot": "boots", "cursed": False,
     "description": "De når hele jorden rundt på én nat. Alle dine tropper kommer lidt før til i kamp.",
     "passiveEffects": [{"stat": "speed", "amount": 1}]},
]


# ── Battlefields ─────────────────────────────────────────────────────────────
# Source of the jul entries in data/combat_layouts.json (python3 chapter_jul_story.py
# --write-layouts copies them in; the check fails if the file differs). What a layout can
# say is all the engine reads (src/combat/CombatLayout.cpp): a width x height hex board
# (offset [col, row]), obstacles of the kinds tree (opaque), barricade (opaque) and stakes
# (shots pass), each breakable; the two deployment zones; who moves first in round one.
# Enemy stacks take the enemy zone's hexes in its order, in the order the guard lists its
# stacks (CombatEngine::placeArmies): each guard below lists its stacks to fit its layout.
def rows_out(h):
    """Rows centre-out: 3, 2, 4, 1, 5, 0, 6 on seven rows."""
    c, out = h // 2, [h // 2]
    for k in range(1, h):
        out += [r for r in (c - k, c + k) if 0 <= r < h]
    return out


def side(cols, h):
    """A deployment zone: these columns, each centre-out (the field's order)."""
    return [[c, r] for c in cols for r in rows_out(h)]


def layout(id, name, w, h, enemy, obstacles=(), first="normal", player=None):
    return {"id": id, "name": name, "width": w, "height": h, "first_move": first,
            "obstacles": [{"cell": list(c), "kind": k} for k, cells in obstacles for c in cells],
            "player_zone": player or side((0, 1), h), "enemy_zone": [list(c) for c in enemy]}


def band_of(col, rows):
    return [(col, r) for r in rows]


JUL_LAYOUTS = [
    # Kulsvierne: the coal throwers stand behind a fence of stakes (shots pass through it),
    # the grimlinger in front; their bonfire in the middle (a barricade) hides an approach.
    layout("jul_kulbaal", "Kulsviernes bål", 11, 7,
           [(10, 3), (10, 2), (8, 3), (8, 2), (8, 4), (10, 4), (10, 1), (10, 5)],
           [("stakes", band_of(9, (1, 2, 3, 4, 5))), ("barricade", [(5, 3)])]),
    # Isvogterne: inside the cave mouth (trees as rock walls); the big one stands in it.
    layout("jul_grotte", "Grottemunden", 11, 7,
           [(8, 3), (8, 2), (8, 4), (9, 3), (9, 2), (9, 4), (10, 3), (10, 2), (10, 4)],
           [("tree", band_of(7, (0, 1, 5, 6)) + band_of(8, (0, 1, 5, 6)) + band_of(9, (0, 6)) + band_of(10, (0, 6)))]),
    # Stjernetyvene: a wide open snowfield; grimlinger on both wings, throwers behind.
    layout("jul_sneslette", "Snesletten", 13, 7,
           [(12, 2), (12, 4), (11, 3), (11, 0), (11, 6), (12, 3), (12, 1), (12, 5), (11, 1), (11, 5)]),
    # Den gamle bro: the river banks are rows of trees; the bridge is three hexes wide.
    layout("jul_gamle_bro", "Den gamle bro", 13, 7,
           [(8, 3), (9, 1), (9, 5), (11, 3), (11, 2), (11, 4), (12, 3), (12, 2), (12, 4)],
           [("tree", [(c, r) for c in (5, 6, 7) for r in (0, 1, 5, 6)])]),
    # Isbroen: a narrow ice bridge, two hexes wide; the throwers on the far bank act first.
    layout("jul_isbro", "Isbroen", 13, 7,
           [(10, 2), (10, 5), (8, 3), (8, 4), (11, 3), (12, 3), (12, 2), (12, 4), (11, 4)],
           [("tree", [(c, r) for c in (5, 6, 7) for r in (0, 1, 2, 5, 6)])], first="enemy_first"),
    # Isfiskerne: out on the open ice, the grimlinger all round Alma's band.
    layout("jul_isen", "Isen", 13, 9,
           [(6, 0), (6, 8), (0, 4), (12, 4), (1, 1), (11, 7), (11, 1), (1, 7), (0, 0), (12, 8)],
           player=[[6, 4], [5, 4], [7, 4], [6, 3], [6, 5], [5, 3], [7, 3], [5, 5], [7, 5]]),
    # Kuldyngen: heaps of coal (barricades) for cover from the throwers.
    layout("jul_kuldynge", "Kuldyngen", 13, 7,
           [(12, 2), (12, 4), (10, 2), (10, 4), (12, 3), (11, 3), (12, 1), (12, 5)],
           [("barricade", [(4, 1), (4, 5), (6, 3), (8, 1), (8, 5)])]),
    # Den smalle kløft: a long corridor three hexes wide; one big stack blocks it.
    layout("jul_kloeft", "Den smalle kløft", 15, 5,
           [(12, 2), (13, 1), (13, 3), (14, 2), (13, 2), (14, 1), (14, 3), (14, 0), (14, 4)],
           [("tree", [(c, r) for c in range(3, 12) for r in (0, 4)])]),
    # Værkstedsporten: a wall (barricades) with one gate; the throwers are safe behind it.
    layout("jul_porten", "Værkstedsporten", 13, 7,
           [(8, 3), (10, 2), (10, 4), (9, 1), (9, 5), (11, 3), (12, 3), (12, 2), (12, 4)],
           [("barricade", band_of(8, (0, 1, 2, 4, 5, 6)))]),
    # Livvagterne: two staggered fences of stakes across the workshop yard.
    layout("jul_gaarden", "Værkstedsgården", 13, 7,
           [(9, 2), (9, 4), (11, 2), (11, 4), (10, 0), (10, 6), (12, 3), (11, 3)],
           [("stakes", band_of(4, (1, 3, 5)) + band_of(8, (0, 2, 4, 6)))]),
    # The hidden ambushes: Alma's band in the middle of a fir lane, the grimlinger out of the
    # firs on both the left and the right, and they act first.
    layout("jul_granbaghold", "Granbagholdet", 13, 9,
           [(0, 4), (12, 4), (1, 2), (11, 6), (1, 6), (11, 2), (0, 3), (12, 5), (0, 5), (12, 3)],
           [("tree", [(c, 0) for c in range(13)] + [(c, 8) for c in range(13)]
             + [(2, 1), (3, 7), (10, 1), (9, 7), (2, 4), (10, 4), (3, 2), (9, 6), (0, 1), (12, 7), (0, 7), (12, 1)])],
           first="enemy_first",
           player=[[6, 4], [5, 4], [7, 4], [6, 3], [6, 5], [5, 3], [7, 3], [5, 5], [7, 5]]),
    # Grimlingekongen: the workshop hall, two rows of workbenches, three lanes between.
    layout("jul_vaerksted", "Julemandens værksted", 13, 7,
           [(10, 3), (10, 1), (10, 5), (12, 2), (12, 4), (11, 0), (11, 6), (12, 3), (11, 3)],
           [("barricade", band_of(4, (1, 2, 4, 5)) + band_of(8, (1, 2, 4, 5)))]),
]
SHIPPED_LAYOUTS = ("field",)   # the engine's own, used as it is


def band(gold, *stacks, item=None, layout=None, crystal=0, hidden=False):
    reward = {"Gold": gold} if gold else {}
    if crystal:
        reward["Crystal"] = crystal
    if item:
        reward["items"] = [item]
    e = {"guards": [{"id": i, "count": n} for i, n in stacks], "reward": reward}
    if layout and layout != "field":
        e["layout"] = layout
    if hidden:
        e["hidden"] = True       # an ambush: no figure on the map until it springs
    return e


# Each fight has its own shape (the stacks are listed in their layout's zone order).
# The totals per fight are wave 2's, split differently; the three new fights are new.
ENCOUNTERS = {
    # part 1, rising
    # Gavetyvene: many small stacks on the open field; each falls fast (the easy start).
    jul.G_FIRST: band(200, ("grimling", 2), ("grimling", 2), ("grimling", 2), ("grimling", 2)),
    # Kulsvierne: throwers behind stakes, grimlinger in front.
    jul.G_COAL: band(200, ("kul_grimling", 3), ("kul_grimling", 2), ("grimling", 4), ("grimling", 4),
                     item=HAT, layout="jul_kulbaal"),
    # Isvogterne: the big ones hold the cave mouth.
    jul.G_ICE: band(200, ("stor_grimling", 2), ("grimling", 6), ("grimling", 6), layout="jul_grotte"),
    # Stjernetyvene: a wide snowfield, grimlinger on both wings.
    jul.G_WAND: band(300, ("kul_grimling", 3), ("kul_grimling", 3), ("stor_grimling", 2), ("grimling", 5),
                     ("grimling", 5), item=WAND, layout="jul_sneslette"),
    # the river: brutes on the old bridge, coal throwers on the ice bridge
    jul.G_BRIDGE: band(400, ("stor_grimling", 5), ("grimling", 7), ("grimling", 7), ("kul_grimling", 4),
                       layout="jul_gamle_bro"),
    jul.G_ICEBRIDGE: band(400, ("kul_grimling", 6), ("kul_grimling", 6), ("grimling", 7), ("grimling", 7),
                          ("stor_grimling", 2), layout="jul_isbro"),
    # beyond
    # Granerne ved stien (hidden, west): small stacks of grimlinger out of the firs, both flanks.
    jul.A_WEST: band(150, ("grimling", 2), ("grimling", 2), ("grimling", 2), ("grimling", 2), ("grimling", 2),
                     layout="jul_granbaghold", hidden=True),
    # Isfiskerne (optional): surrounded on the open ice.
    jul.G_FISH: band(300, ("kul_grimling", 3), ("kul_grimling", 3), ("grimling", 4), ("grimling", 4),
                     ("grimling", 4), ("grimling", 4), crystal=4, layout="jul_isen"),
    jul.G_LONG: band(250, ("kul_grimling", 4), ("kul_grimling", 4), ("grimling", 6), ("grimling", 6),
                     item=MITTENS, layout="jul_kuldynge"),
    # Den smalle kløft: one big stack in a corridor.
    jul.G_SHORT: band(400, ("stor_grimling", 6), ("grimling", 4), ("grimling", 4), layout="jul_kloeft"),
    # Kanetyvene (optional): nearly all throwers on the small field; rush them.
    jul.G_SLEIGH: band(200, ("kul_grimling", 4), ("kul_grimling", 4), ("kul_grimling", 4), ("stor_grimling", 1)),
    jul.G_GATE: band(300, ("stor_grimling", 4), ("kul_grimling", 4), ("kul_grimling", 4), ("grimling", 8),
                     ("grimling", 8), layout="jul_porten"),
    # Grantyvene (hidden, east, the last leg): a medium ambush, both flanks.
    jul.A_EAST: band(250, ("grimling", 4), ("grimling", 4), ("grimling", 4), ("grimling", 4), ("kul_grimling", 3),
                     ("kul_grimling", 3), layout="jul_granbaghold", hidden=True),
    jul.G_GUARD: band(300, ("stor_grimling", 3), ("stor_grimling", 3), ("kul_grimling", 4), ("kul_grimling", 4),
                      ("grimling", 6), ("grimling", 6), item=BOOTS, layout="jul_gaarden"),
    jul.G_KING: band(0, ("grimlingekonge", 1), ("stor_grimling", 2), ("stor_grimling", 2), ("kul_grimling", 4),
                     ("kul_grimling", 4), ("grimling", 4), ("grimling", 4), layout="jul_vaerksted"),
}
PICKUPS = {
    jul.P_SACK: {"reward": {"Gold": 300}},
    jul.P_MEADOW: {"reward": {"Gold": 100}},
    jul.P_ICICLES: {"reward": {"Crystal": 3}},
    jul.P_COAL: {"reward": {"Gold": 150}},
    jul.P_CAVE: {"reward": {"Crystal": 3}},
    jul.P_STARS: {"reward": {"Gold": 200}},
    jul.P_ROAD: {"reward": {"Gold": 350}},
    jul.P_FIRE: {"reward": {"Gold": 300}},
    jul.P_CAPTIVE: {"reward": {"Gold": 400}},
    jul.P_SLEIGH: {"reward": {"Gold": 300}},
    jul.P_GATE: {"reward": {"Gold": 200}},
    jul.P_GUARD: {"reward": {"Gold": 300}},
}

ENDING = {
    "id": "glaedelig_jul", "heading": "Glædelig jul",
    "body": "Julemanden er fri, gaverne er reddet, og stjernen lyser igen over Nissehytten.",
    "frames": [
        {"scene": "road", "text": "Grimlingerne løber, så sneen fyger.\nJulemanden spænder bukkene for kanen."},
        {"scene": "road", "text": "Kanen flyver hjem over granerne.\nBjælden ringer hele vejen."},
        {"scene": "home", "text": "Ved Nissehytten tænder stjernen i toppen af træet igen.\nJulemanden er kommet hjem."},
        {"scene": "home", "text": f"Glædelig jul, {HERO}."},
    ],
}


def julenat(land):
    s = ch1.Story(jul.STEM, [])                      # no companions: the nisser are the company
    s.root["start_army"] = START_ARMY
    s.root["start_resources"] = {"Gold": START_GOLD}
    s.encounters["defaults"] = {"guard": band(0, ("grimling", 8))}
    s.encounters["objects"] = ENCOUNTERS
    s.encounters["pickups"] = PICKUPS
    cell = {o["name"]: (o["q"], o["r"]) for o in land.objects}

    # The main quest names no guard: a place named in an open quest is somewhere to go.
    s.quest("julemand", "Find Julemanden",
            "Stjernen på træet er gået ud, og kanebjælden er tavs: Julemanden er ikke kommet hjem. "
            "Hans værksted ligger langt mod øst, på den anden side af elven.", main=True)
    s.quest("bro", "Over elven",
            f"To broer fører over elven, og grimlingerne holder dem begge: {jul.G_BRIDGE} lige mod øst "
            f"og {jul.G_ICEBRIDGE} bag {jul.GOAT_STABLE} mod nord. Du behøver kun den ene. "
            f"Saml nisser først: i {jul.NISSE_HOME} derhjemme og i {jul.SNOW_FORT} på {jul.MEADOW} mod vest.")
    s.quest("krystaller", "Iskrystaller",
            f"Sneboldkasterne i {jul.SNOW_FORT} vil have iskrystaller for at gå med. "
            f"{jul.ICE_CAVE} nord for {jul.MEADOW} er fuld af dem, men grimlingerne har sat sig på den.")

    s.trig("start", {"event": "start"},
           {"quest": "julemand"}, {"quest": "bro"}, {"reveal": [*land.start, 6]},
           {"scene": {"frames": [
               {"scene": "home", "text": "Der er kun få dage til jul.\nStjernen i toppen af træet ved Nissehytten er gået ud."},
               {"scene": "home", "text": "Og kanebjælden har ikke ringet.\nJulemanden er ikke kommet hjem."}]}},
           say((OLD, f"Stjernen lyser kun, når Julemanden er hjemme, {HERO}. Der er noget galt."),
               (HERO, "Så henter jeg ham. Hvem går med?"),
               (OLD, f"Spørg i {jul.NISSE_HOME} lige her, og i {jul.SNOW_FORT} mod vest. Gå ikke over elven med for få.")))
    # Granerne ved stien: hidden on the lower way to the meadow. Warned two hexes before.
    s.trig("west_near", {"event": "near", "name": jul.A_WEST, "within": NEAR},
           say((OLD, f"Der rasler noget i grantræerne langs stien, {HERO}. Pas på dig selv.")))
    s.trig("west_ambush", {"event": "engage", "name": jul.A_WEST},
           say((HERO, "Grimlinger! De springer frem fra begge sider!")))
    s.trig("west_won", {"event": "encounter_won", "name": jul.A_WEST},
           say((HERO, "Væk med jer. Nu ved jeg, hvorfor Gamle Nis aldrig går den vej.")))
    s.trig("home", {"event": "visit", "name": jul.HOME},
           say((OLD, "Der kommer nye nisser til hver uge. Bliver I for få, så kom hjem og hent flere."),
               (OLD, f"Og {jul.CHEST} bliver fyldt med guld hver uge. Det er til nye hjælpere.")))
    # The weekly gold: the engine's watermill kind of site, once a week for a visit.
    s.trig("chest", {"event": "visit", "name": jul.CHEST},
           say((HERO, "Guld! Og kisten fyldes op igen hver uge. Så kommer jeg tilbage.")))
    s.trig("store", {"event": "visit", "name": jul.STORE},
           say((HERO, "Et gavelager med guld i. Nisserne lægger nyt til hver uge.")))
    s.trig("nisseboet", {"event": "capture", "name": jul.NISSE_HOME},
           say((HERO, "Huerne på, alle sammen. Vi skal hente Julemanden.")))

    # West: the meadow, the fort, the ice.
    # The cave may be taken before the fort is found: then the quest is never opened.
    s.trig("fort", {"event": "capture", "name": jul.SNOW_FORT},
           say((HERO, "Sneboldkasterne vil have iskrystaller for at gå med. Til sneboldene, siger de.")),
           {"if": {"trigger_fired": "cave"},
            "then": [say((HERO, f"Godt, at {jul.ICE_CAVE} allerede er vores."))],
            "else": [{"quest": "krystaller"},
                     say((HERO, f"De skinner som dem i {jul.ICE_CAVE}, nord for engen."))]})
    s.trig("ice_seen", {"event": "engage", "name": jul.G_ICE},
           say((HERO, "Grimlingerne sidder foran grotten og slikker på istapperne. Væk med jer!")))
    s.trig("cave", {"event": "capture", "name": jul.ICE_CAVE},
           {"if": {"trigger_fired": "fort"}, "then": [{"quest_done": "krystaller"}]},
           say((HERO, "Grotten gror nye krystaller hver nat. Vi skal bare vente lidt på dem.")))
    s.trig("coal_burners_seen", {"event": "engage", "name": jul.G_COAL},
           say((HERO, "De bager kulkager over bålet. Det lugter forfærdeligt.")))
    s.trig("coal_burners_won", {"event": "encounter_won", "name": jul.G_COAL},
           say((HERO, "Oldefars hue! Den har de brugt som grydelap. Den skal på igen."),
               (OLD, f"Ting hjælper kun, når du har dem på, {HERO}. Tag dem på under Alma og ting (H).")))
    s.trig("wand_seen", {"event": "engage", "name": jul.G_WAND},
           say((HERO, "Den stav er stjålet fra Julemandens værksted. Se, den drysser stjerner!")))
    s.trig("wand_won", {"event": "encounter_won", "name": jul.G_WAND},
           say((HERO, "Tryllestaven! Nu kan jeg kalde stjerneskud ned i kamp. Den skal bare hvile lidt imellem.")))

    # The first fight: easy, and it frees the julebukke.
    s.trig("thieves_seen", {"event": "engage", "name": jul.G_FIRST},
           say((HERO, "Grimlinger! Og de har bundet stalddøren til med gavebånd.")))
    s.trig("goats_free", {"event": "encounter_won", "name": jul.G_FIRST},
           {"troops": FREED_GOATS},
           say((GOAT, "Mæh. Endelig. De ville spænde os for en kane fuld af kul."),
               (HERO, "En buk, der kan tale?"),
               (GOAT, f"Kun i julen. Vi går med dig. Resten står inde i {jul.GOAT_STABLE}.")))
    s.trig("stable", {"event": "capture", "name": jul.GOAT_STABLE},
           say((GOAT, "Tag så mange med, som du har råd til. Bukke er ikke gratis. Vi spiser en del."),
               (GOAT, f"Stien bagved fører til {jul.G_ICEBRIDGE}. Der står kulkasterne og fryser.")))
    s.trig("sack", {"event": "visit", "name": jul.P_SACK},
           say((HERO, "En af Julemandens sække. De har slæbt den hele vejen fra værkstedet.")))

    # The river: two bridges, one is enough. Each beat is overtaken once the other bridge
    # is won ("unless"), so the story asks for one crossing, not both.
    east = {"quest_done": "bro"}
    ways = (f"Værkstedet ligger mod øst, og der er to veje dertil: den korte gennem {jul.G_SHORT} "
            f"og den lange forbi {jul.G_LONG}.")
    s.trig("bridge_seen", {"event": "engage", "name": jul.G_BRIDGE, "unless": "ice_bridge_won"},
           say((HERO, "De store står forrest. Godt, at vi også er mange.")))
    s.trig("bridge_won", {"event": "encounter_won", "name": jul.G_BRIDGE, "unless": "ice_bridge_won"},
           east, {"reveal": [*cell[jul.SIGN], 4]},
           {"quest_text": ["julemand", "Broen er fri. " + ways]},
           say((HERO, "Se sporene. Kanen er trukket mod øst.")))
    s.trig("ice_bridge_seen", {"event": "engage", "name": jul.G_ICEBRIDGE, "unless": "bridge_won"},
           say((HERO, "Broen er af is, og de kaster kul fra den anden side. Hurtigt over!")))
    s.trig("ice_bridge_won", {"event": "encounter_won", "name": jul.G_ICEBRIDGE, "unless": "bridge_won"},
           east, {"reveal": [*cell[jul.G_ICEBRIDGE], 4]},
           {"quest_text": ["julemand", f"{jul.G_ICEBRIDGE} er fri. " + ways + f" Herfra er der kortest til {jul.G_LONG}."]},
           say((HERO, "Vi er ovre. Og der er kulstøv i sneen hele vejen mod øst.")))
    s.trig("road_gifts", {"event": "visit", "name": jul.P_ROAD},
           say((HERO, "Gaver, tabt i sneen. Nogen har haft travlt med at komme væk.")))
    s.trig("sign", {"event": "visit", "name": jul.SIGN},
           say((HERO, "Et skilt. Kløften: den korte vej. Nogen har tegnet en meget stor grimling på."),
               (HERO, "Kuldyngen: den lange vej. Og jeg kan høre nogen råbe om hjælp derinde.")))
    # Isfiskerne: an optional fight in the dead end at the frozen lake, off the short way. The
    # warning comes as she nears it ("near" names no objective, so the fight stays optional).
    s.trig("fish_near", {"event": "near", "name": jul.G_FISH, "within": NEAR},
           say((HERO, "Grimlinger, der fisker gennem isen. Går vi derned, omringer de os.")))
    s.trig("fire", {"event": "visit", "name": jul.P_FIRE},
           say((HERO, "Bålet er lige gået ud. De har fyret op med gavepapir, de bæster.")))

    # The long way: the coal heap, captive nisser, the purse behind the guard.
    s.trig("coal_seen", {"event": "engage", "name": jul.G_LONG},
           say((HERO, "De har bundet nisser til kulsækkene! Pas på, de kaster langt.")))
    s.trig("coal_won", {"event": "encounter_won", "name": jul.G_LONG},
           {"troops": FREED_NISSER},
           say((HERO, "I er fri. Og ingen af jer vil hjem? Godt. Så går I med.")))
    s.trig("purse", {"event": "visit", "name": jul.P_CAPTIVE},
           say((HERO, "Julemandens pung. Han har kastet den fra sig, så nogen kunne finde vej.")))
    # The short way (Den smalle kløft) has no beat of its own: the sign says what waits there,
    # and a guard the story does not name is one the player is free to walk round.
    s.trig("camp", {"event": "capture", "name": jul.NISSE_CAMP},
           say((HERO, "Flere nisser! De har gemt sig her, siden grimlingerne kom.")))
    # Kanetyvene: an optional fight in the dead end before the overturned sleigh.
    s.trig("sleigh_seen", {"event": "engage", "name": jul.G_SLEIGH},
           say((HERO, "De har bundet Julemandens kanebukke til et træ. Og de kaster kul efter os!")))
    s.trig("sleigh_won", {"event": "encounter_won", "name": jul.G_SLEIGH},
           {"troops": FREED_SLEIGH},
           say((HERO, "Julemandens egne kanebukke. De vil med og hente ham hjem.")))
    s.trig("sleigh", {"event": "visit", "name": jul.P_SLEIGH},
           say((HERO, "Julemandens kane. Væltet. Og bjælden er revet af.")))

    # The gate, the king's guard, then the king.
    s.trig("gate_seen", {"event": "engage", "name": jul.G_GATE},
           say((HERO, "Der er lys i værkstedet. Og nogen griner. Det er ikke Julemanden.")))
    s.trig("gate_won", {"event": "encounter_won", "name": jul.G_GATE},
           {"troops": FREED_WORKSHOP}, {"reveal": [*cell[jul.G_GUARD], 4]},
           say((HERO, "Værkstedsnisserne! De har siddet låst inde i portstuen hele tiden. Kom med.")),
           {"quest_text": ["julemand", f"Porten er åben. Den sidste sti til {jul.WORKSHOP} går gennem granskoven, "
                                       "og kongens livvagter står for enden af den."]})
    s.trig("fold", {"event": "capture", "name": jul.GOAT_FOLD},
           say((GOAT, "Mine fætre. De er sure, men de stanger godt.")))
    # Gavepakkerne: on the main path, no fight. The rustle in the firs is friends.
    s.trig("packers", {"event": "visit", "name": jul.PACKERS},
           {"troops": FREED_PACKERS},
           say((HERO, "Der rasler noget i granerne... Hvem der?"),
               (HERO, "Nisser! Pakkenisserne fra værkstedet. De har gemt sig og pakket gaver i smug."),
               (HERO, "De vil med og hjælpe. Kom bare, jo flere vi er, jo bedre.")))
    # Grantyvene: hidden on the last leg, past the packing nisser.
    s.trig("east_near", {"event": "near", "name": jul.A_EAST, "within": NEAR},
           say((HERO, "Hør. Det rasler igen i granerne. Og det lyder ikke som nisser.")))
    s.trig("east_ambush", {"event": "engage", "name": jul.A_EAST},
           say((HERO, "De springer frem fra begge sider! Stil jer sammen!")))
    s.trig("east_won", {"event": "encounter_won", "name": jul.A_EAST},
           say((HERO, "Kongens spejdere. Så ved han, at vi kommer.")))
    s.trig("guard_seen", {"event": "engage", "name": jul.G_GUARD},
           say((HERO, "Kongens livvagter. De har kagedåser på hovedet, alle sammen.")))
    s.trig("guard_won", {"event": "encounter_won", "name": jul.G_GUARD},
           {"reveal": [*cell[jul.WORKSHOP], 4]},
           say((HERO, "Julemandens støvler. Så går han rundt i strømpesokker derinde.")),
           {"quest_text": ["julemand", f"{KING} selv står foran {jul.WORKSHOP}."]})
    s.trig("king_seen", {"event": "engage", "name": jul.G_KING},
           say((KING, "Julemanden har travlt. Han pakker gaver. Til mig. Alle sammen."),
               (HERO, "Og det er hans kanebjælde, du har om halsen."),
               (KING, "Min nu. Den siger ding, når jeg går. Kom og tag den, lille hue.")))
    s.trig("king_won", {"event": "encounter_won", "name": jul.G_KING},
           {"quest_done": "julemand"},
           say((SANTA, f"{HERO}! Jeg kunne høre bjælden komme nærmere. Jeg troede, det var ham igen."),
               (HERO, "Stjernen er gået ud derhjemme. Kom nu."),
               (SANTA, "Så spænd bukkene for. Vi har en hel jul at nå, og kun én nat.")),
           {"ending": ENDING})
    return s


def campaign(maps_rel):
    return {"chapters": [dict(CHAPTER, maps=[{
        "id": MAP_ID, "title": MAP_TITLE, "map": f"{maps_rel}/{jul.STEM}.json",
        "encounters": f"{maps_rel}/{jul.STEM}.encounters.json",
        "triggers": f"{maps_rel}/{jul.STEM}.triggers.json", "max_level": LEVEL_CAP}])]}


def player_text(s):
    """Every string the player reads from this map's story, with where it is."""
    for q in s.root["quests"]:
        yield f"quest {q['id']}", q["title"]
        yield f"quest {q['id']}", q["text"]
    for t in s.root["triggers"]:
        for a in ch1.walk_actions(t["do"]):
            for speaker, text in a.get("say", []):
                yield f"trigger {t['id']}", text
            if "quest_text" in a:
                yield f"trigger {t['id']}", a["quest_text"][1]
            for frame in a.get("scene", a.get("ending", {})).get("frames", []):
                yield f"trigger {t['id']}", frame["text"]
            if "ending" in a:
                yield f"trigger {t['id']}", a["ending"]["heading"]
                yield f"trigger {t['id']}", a["ending"]["body"]


def check(s, land, out, data_out, camp):
    """The shared chapter checks (names, reachability, chokes by guard zone, conditions,
    three lines a beat), then what this game adds."""
    ch1.TITLES[jul.STEM] = (MAP_ID, MAP_TITLE, LEVEL_CAP)
    problems, report = ch1.check([s], [land], out, data_out, camp=camp, tips=False)
    units = {u["id"]: u for u in json.loads((ROOT / "data/units.json").read_text())["units"]}
    doc = json.loads((ROOT / "data/units.json").read_text())
    if not any(f.get("id") == "nisser" for f in doc.get("factions", [])):
        problems.append("units.json: no faction 'nisser'")
    for uid in ("nisse", "snebold_nisse", "julebuk"):
        if units.get(uid, {}).get("faction") != "nisser":
            problems.append(f"units.json: {uid} is not a unit of the faction 'nisser'")
    for uid in ("grimling", "kul_grimling", "stor_grimling", "grimlingekonge"):
        if uid not in units or units[uid].get("faction"):
            problems.append(f"units.json: {uid} is missing or has a faction")
    for st in s.root["start_army"] + FREED_GOATS + FREED_NISSER + FREED_WORKSHOP + FREED_SLEIGH + FREED_PACKERS:
        if units.get(st["id"], {}).get("faction") != "nisser":
            problems.append(f"{s.stem}: {st['id']} joins the hero but is not one of the nisser")
    m = json.loads((out / f"{s.stem}.json").read_text())
    for o in m["objects"]:
        if o["type"] == "dwelling" and units.get(o.get("kind"), {}).get("faction") != "nisser":
            problems.append(f"{s.stem}: dwelling {o['name']} sells '{o.get('kind')}', not one of the nisser")
    # The gadgets: items.json holds exactly JUL_ITEMS, and each is dropped by one guard.
    on_file = {i["id"]: i for i in json.loads((ROOT / "data/items.json").read_text())["items"]}
    for item in JUL_ITEMS:
        if on_file.get(item["id"]) != item:
            problems.append(f"items.json: '{item['id']}' differs from JUL_ITEMS (run chapter_jul_story.py --write-items)")
        droppers = [n for n, e in s.encounters["objects"].items() if item["id"] in e["reward"].get("items", [])]
        if len(droppers) != 1:
            problems.append(f"{s.stem}: item {item['id']} wants exactly one guard that drops it (has {droppers})")
        for text in (item["name"], item["description"]):
            if any(ch.isdigit() for ch in text):
                problems.append(f"items.json: '{item['id']}' shows a number")
    cellq = {o["name"]: o["q"] for o in m["objects"]}
    if not any(cellq[n] > cellq[jul.G_BRIDGE] for n, e in s.encounters["objects"].items() if e["reward"].get("items")):
        problems.append(f"{s.stem}: no gadget drops east of the river")
    # Sneboldkastere cost ice crystals; the map has a cave and loose crystals west of the river.
    if units["snebold_nisse"]["cost"].get("Crystal", 0) <= 0:
        problems.append("units.json: snebold_nisse costs no Crystal")
    # One crossing is enough: each bridge beat is overtaken by the other bridge's victory.
    by_id = {t["id"]: t for t in s.root["triggers"]}
    for mine, other in (("bridge", "ice_bridge"), ("ice_bridge", "bridge")):
        for beat in (f"{mine}_seen", f"{mine}_won"):
            if by_id[beat]["when"].get("unless") != f"{other}_won":
                problems.append(f"{s.stem}: trigger {beat} must give way once {other}_won has fired")
    # Battlefields: data/combat_layouts.json holds exactly JUL_LAYOUTS; each is valid as the
    # engine checks it; each fight's stacks fit its board; every fight's layout is known.
    shipped = json.loads((ROOT / "data/combat_layouts.json").read_text())
    by_layout = {l["id"]: l for l in shipped["layouts"]}
    for l in JUL_LAYOUTS:
        if by_layout.get(l["id"]) != l:
            problems.append(f"combat_layouts.json: '{l['id']}' differs from JUL_LAYOUTS (run chapter_jul_story.py --write-layouts)")
        for p in layout_problems(l, shipped["obstacle_kinds"]):
            problems.append(f"combat layout '{l['id']}': {p}")
    known = {l["id"] for l in JUL_LAYOUTS} | set(SHIPPED_LAYOUTS)
    used = {}
    for name, e in s.encounters["objects"].items():
        lid = e.get("layout", "field")
        used.setdefault(lid, []).append(name)
        if lid not in known or lid not in by_layout:
            problems.append(f"{s.stem}: {name} fights on an unknown layout '{lid}'")
            continue
        if len(e["guards"]) > min(MAX_STACKS, len(by_layout[lid]["enemy_zone"])):
            problems.append(f"{s.stem}: {name} brings {len(e['guards'])} stacks; '{lid}' holds fewer")
    for l in JUL_LAYOUTS:
        if l["id"] not in used:
            problems.append(f"combat layout '{l['id']}' is not used by any fight")
    # Optional fights pay in something other than gadgets; the main path has a fight east of the bridges.
    for g in (jul.G_FISH, jul.G_SLEIGH):
        if s.encounters["objects"][g]["reward"].get("items"):
            problems.append(f"{s.stem}: the optional fight {g} drops a gadget")
    # Hidden ambushes: exactly the map's HIDDEN guards are hidden; each is a guard on the map,
    # on a cell of its own, fights on the flank board, is named by no quest and by no trigger
    # but its warning, its engage and its win; and its warning comes first on every route
    # (shut the warned ring and the ambush cannot be reached from the start).
    hidden = sorted(n for n, e in s.encounters["objects"].items() if e.get("hidden"))
    if hidden != sorted(jul.HIDDEN):
        problems.append(f"{s.stem}: hidden guards are {hidden}, the map says {sorted(jul.HIDDEN)}")
    objs = {o["name"]: o for o in m["objects"]}
    for name in jul.HIDDEN:
        o = objs.get(name)
        if not o or o["type"] != "guard":
            problems.append(f"{s.stem}: hidden {name} is not a guard object on the map")
            continue
        at = (o["q"], o["r"])
        if [x["name"] for x in m["objects"] if (x["q"], x["r"]) == at] != [name]:
            problems.append(f"{s.stem}: hidden {name} shares its cell with a site")
        if s.encounters["objects"][name].get("layout") != "jul_granbaghold":
            problems.append(f"{s.stem}: hidden {name} does not fight on jul_granbaghold")
        for q in s.root["quests"]:
            if name in q["title"] or name in q["text"]:
                problems.append(f"{s.stem}: quest {q['id']} names the hidden {name}")
        for where, text in player_text(s):
            if name in text:
                problems.append(f"{s.stem}: {where} names the hidden {name}")
        naming = {}
        for t in s.root["triggers"]:
            w = t["when"]
            if w.get("name") == name or name in w.get("names", []):
                naming.setdefault(w["event"], []).append(t)
        if sorted(naming) != ["encounter_won", "engage", "near"] or len(naming["near"]) != 1:
            problems.append(f"{s.stem}: hidden {name} wants one near warning, an engage and a win beat "
                            f"(has {sorted(naming)})")
            continue
        within = naming["near"][0]["when"].get("within")
        if within != NEAR:
            problems.append(f"{s.stem}: the warning for {name} reaches {within} hexes, not {NEAR}")
        ring = frozenset(c for c in land.tiles if 0 < jul.dist(c, at) <= NEAR)
        if jul.dist(land.start, at) <= NEAR:
            problems.append(f"{s.stem}: the start is already inside the warning for {name}")
        if at in jul.reach(land.tiles, land.start, ring):
            problems.append(f"{s.stem}: a route reaches {name} without its warning")
    # Weekly gold: the two watermill-kind sites, each with a visit beat that says "every week".
    mills = sorted(o["name"] for o in m["objects"] if o["type"] == "mill")
    if mills != sorted((jul.CHEST, jul.STORE)) or any(o.get("kind") != jul.WEEKLY for o in m["objects"] if o["type"] == "mill"):
        problems.append(f"{s.stem}: the weekly gold sites are {mills}, want {jul.CHEST} and {jul.STORE} ({jul.WEEKLY})")
    for name in (jul.CHEST, jul.STORE):
        beats = [t for t in s.root["triggers"] if t["when"].get("event") == "visit" and t["when"].get("name") == name]
        if len(beats) != 1 or not any("hver uge" in text for a in ch1.walk_actions(beats[0]["do"]) for _, text in a.get("say", [])):
            problems.append(f"{s.stem}: {name} wants one visit beat that says it pays every week")
    king = s.encounters["objects"][jul.G_KING]["guards"]
    if [g for g in king if g["id"] == "grimlingekonge"] != [{"id": "grimlingekonge", "count": 1}]:
        problems.append(f"{s.stem}: the last fight wants exactly one grimlingekonge")
    # Speakers: the cast and no one else. Julemanden speaks only once he is free.
    for t in s.root["triggers"]:
        for a in ch1.walk_actions(t["do"]):
            for speaker, _ in a.get("say", []):
                if speaker not in CAST:
                    problems.append(f"{s.stem}: trigger {t['id']} has a speaker outside the cast: {speaker}")
                if speaker == SANTA and t["id"] != "king_won":
                    problems.append(f"{s.stem}: {SANTA} speaks before he is freed (trigger {t['id']})")
    if s.root["start_companions"]:
        problems.append(f"{s.stem}: this map has no companions")
    # The map ends where Julemanden is freed, and nowhere else.
    endings = [t["id"] for t in s.root["triggers"] for a in ch1.walk_actions(t["do"]) if "ending" in a]
    if endings != ["king_won"]:
        problems.append(f"{s.stem}: the ending belongs to king_won alone (found {endings})")
    # Plain text: no numbers leak, lines stay short.
    for where, text in player_text(s):
        if any(ch.isdigit() for ch in text):
            problems.append(f"{s.stem}: {where} shows a number: {text!r}")
    for t in s.root["triggers"]:
        for a in ch1.walk_actions(t["do"]):
            for speaker, text in a.get("say", []):
                if len(text) > 90:
                    problems.append(f"{s.stem}: trigger {t['id']}: a line of {len(text)} characters (90 at most)")
    if camp["chapters"] != [dict(CHAPTER, maps=camp["chapters"][0]["maps"])] or len(camp["chapters"][0]["maps"]) != 1:
        problems.append("campaign.json: wants exactly one chapter with one map")
    return problems, report


def write(out, data_out=None):
    """Write the story files and campaign.json, check them, print the report. False = check failed."""
    out = Path(out)
    data_out = Path(data_out) if data_out else out.parent
    land = jul.julenat()
    s = julenat(land)
    (out / f"{s.stem}.triggers.json").write_text(json.dumps(s.root, indent=2, ensure_ascii=False) + "\n")
    enc = {"_comment": f"Guard armies and rewards for {s.stem}.json, keyed by object name. Generated by scripts/chapter_jul_story.py."}
    enc.update(s.encounters)
    (out / f"{s.stem}.encounters.json").write_text(json.dumps(enc, indent=2, ensure_ascii=False) + "\n")
    n_lines = sum(len(ch1.lines_of([a])) for t in s.root["triggers"] for a in ch1.walk_actions(t["do"]))
    print(f"Wrote {s.stem}.triggers.json: {len(s.root['quests'])} quests, {len(s.root['triggers'])} triggers, "
          f"{n_lines} dialogue lines; {s.stem}.encounters.json: {len(s.encounters['objects'])} guards, "
          f"{len(s.encounters['pickups'])} pickups")
    maps_rel = out.resolve().relative_to(data_out.resolve()).as_posix()
    camp = campaign(maps_rel)
    (data_out / "campaign.json").write_text(json.dumps(camp, indent=2, ensure_ascii=False) + "\n")
    print(f"Wrote campaign.json: chapter '{CHAPTER['title']}', 1 map ({MAP_ID} {MAP_TITLE})")
    problems, report = check(s, land, out, data_out, camp)
    print("\n".join(report))
    if problems:
        print("CHECK FAILED:\n  " + "\n  ".join(problems))
        return False
    print(f"Check passed ({jul.STEM}): every named object exists and is reachable, the gate, the king's guard and "
          f"the king each close the way to {jul.WORKSHOP}, {len(JUL_ITEMS)} gadgets each drop from one guard, "
          f"{len(CAST)} speakers, no numbers in the text, campaign.json holds this map only.")
    return True


MAX_STACKS = 7          # ArmyRule::SLOTS: the most stacks one side brings, and the least a zone holds


def layout_problems(l, kinds):
    """What src/combat/CombatLayout.cpp validateCombatLayout refuses, in Python."""
    w, h = l["width"], l["height"]
    hexes = lambda cells: [(c, r - (c - (c & 1)) // 2) for c, r in cells]
    inside = lambda c, r: 0 <= c < w and 0 <= r < h
    out = []
    if l["first_move"] not in ("normal", "enemy_first", "player_first"):
        out.append(f"first_move {l['first_move']}")
    blocked = set()
    for o in l["obstacles"]:
        if o["kind"] not in kinds:
            out.append(f"unknown obstacle kind {o['kind']}")
        if not inside(*o["cell"]):
            out.append(f"obstacle {o['cell']} outside the grid")
        if tuple(o["cell"]) in blocked:
            out.append(f"two obstacles on {o['cell']}")
        blocked.add(tuple(o["cell"]))
    for zname in ("player_zone", "enemy_zone"):
        z = [tuple(c) for c in l[zname]]
        if len(z) < MAX_STACKS:
            out.append(f"{zname} has {len(z)} hexes ({MAX_STACKS} at least)")
        if len(set(z)) != len(z):
            out.append(f"{zname} lists a hex twice")
        for c in z:
            if not inside(*c) or c in blocked:
                out.append(f"{zname} hex {list(c)} is outside or under an obstacle")
    if set(map(tuple, l["player_zone"])) & set(map(tuple, l["enemy_zone"])):
        out.append("player_zone and enemy_zone overlap")
    open_cells = [(c, r) for c in range(w) for r in range(h) if (c, r) not in blocked]
    axial = dict(zip(hexes(open_cells), open_cells))
    seen, todo = {next(iter(axial))}, [next(iter(axial))]
    while todo:
        q, r = todo.pop()
        for dq, dr in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, -1), (-1, 1)):
            n = (q + dq, r + dr)
            if n in axial and n not in seen:
                seen.add(n)
                todo.append(n)
    if len(seen) != len(axial):
        out.append("obstacles cut the open hexes apart")
    return out


def write_layouts():
    """Copy JUL_LAYOUTS into data/combat_layouts.json: replace the entries with these ids,
    append the new ones; the file keeps its own one-line-per-entry style."""
    path = ROOT / "data/combat_layouts.json"
    doc = json.loads(path.read_text())
    mine = {l["id"]: l for l in JUL_LAYOUTS}
    doc["layouts"] = [mine.pop(l["id"], l) for l in doc["layouts"]] + [l for l in JUL_LAYOUTS if l["id"] in mine]
    d = lambda v: json.dumps(v, ensure_ascii=False)
    out = ["{", f'  "_comment": {d(doc["_comment"])},', '  "obstacle_kinds": {']
    kinds = list(doc["obstacle_kinds"].items())
    for i, (k, v) in enumerate(kinds):
        out.append(f'    {d(k)}: {{{", ".join(f"{d(a)}: {d(b)}" for a, b in v.items())}}}' + ("," if i < len(kinds) - 1 else ""))
    out += ["  },", '  "layouts": [']
    for li, l in enumerate(doc["layouts"]):
        out.append("    {")
        for ki, (k, v) in enumerate(l.items()):
            comma = "," if ki < len(l) - 1 else ""
            if k == "obstacles" and v:
                out.append('      "obstacles": [')
                out += [f'        {{"cell": {d(o["cell"])}, "kind": {d(o["kind"])}}}' + ("," if oi < len(v) - 1 else "")
                        for oi, o in enumerate(v)]
                out.append("      ]" + comma)
            elif isinstance(v, list):
                out.append(f'      {d(k)}: [{", ".join(d(c) for c in v)}]' + comma)
            else:
                out.append(f'      {d(k)}: {d(v)}' + comma)
        out.append("    }" + ("," if li < len(doc["layouts"]) - 1 else ""))
    path.write_text("\n".join(out + ["  ]", "}"]) + "\n")
    print(f"Wrote combat_layouts.json: {len(JUL_LAYOUTS)} jul layouts ({', '.join(l['id'] for l in JUL_LAYOUTS)})")


def write_items():
    """Copy JUL_ITEMS into data/items.json: replace the entries with these ids, append the new ones."""
    path = ROOT / "data/items.json"
    doc = json.loads(path.read_text())
    mine = {i["id"]: i for i in JUL_ITEMS}
    doc["items"] = [mine.pop(i["id"], i) for i in doc["items"]] + [i for i in JUL_ITEMS if i["id"] in mine]
    path.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n")
    print(f"Wrote items.json: {len(JUL_ITEMS)} jul items ({', '.join(i['id'] for i in JUL_ITEMS)})")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    ap.add_argument("--out", type=Path, default=ROOT / "data" / "maps")
    ap.add_argument("--data-out", type=Path, default=None)
    ap.add_argument("--write-items", action="store_true", help="first copy JUL_ITEMS into data/items.json")
    ap.add_argument("--write-layouts", action="store_true", help="first copy JUL_LAYOUTS into data/combat_layouts.json")
    args = ap.parse_args()
    if args.write_items:
        write_items()
    if args.write_layouts:
        write_layouts()
    args.out.mkdir(parents=True, exist_ok=True)
    if not write(args.out, args.data_out):
        sys.exit(1)


if __name__ == "__main__":
    main()
