#!/usr/bin/env python3
"""
gen_chapter_jul.py — the one map of "Julemandens nisser": jul.1 Julenat.

A snowy labyrinth (gen_chapter1's Land: everything is wall, the trails are carved).
Every open cell is snow at move cost 1.0; the walls are forest (drawn as Christmas
trees), a few peaks behind the workshop and one frozen lake. West to east:

    PART 1 (west of the river; open: wide clearings and a loop)
        Nissehytten      home; the hero starts beside it
        Nisseboet        dwelling: nisse, in the home clearing
        Julemandens pengekiste  weekly gold (a "mill" of kind watermill): in the home clearing,
                         where the player comes back each week for new nisser anyway
        Vestengen        the big meadow west of home, reached by two ways (a loop)
        Snefortet        dwelling: snebold_nisse, in the meadow (they cost ice crystals)
        Granerne ved stien  hidden: grimlinger in the firs on the lower way from home to the meadow
        Isvogterne       guard in the trail north of the meadow; behind it
        Isgrotten        crystal_mine: ice crystals every day, with a crystal pile
        Kulsvierne       guard in the dead end south of the meadow; crystals and a gift behind
        Stjernetyvene    guard north of the loop (they carry the wand); a gift behind
        Gavetyvene       the first, easy guard, in the trail north of the fork
        Bukkestalden     dwelling: julebuk, in the room behind that guard
    THE RIVER: two crossings, each with its guard on the far bank cell
        Den gamle bro    east of the fork: the direct road
        Isbroen          north-east of Bukkestalden: lands on the long way, near Kuldyngen
    BEYOND
        Vejskiltet       the sign at the first clearing: two ways east
        Den smalle kløft the short way (hard guard, gold only)
        Isfiskerne       a dead end off the short way, at the frozen lake: an optional fight
        Kuldyngen        the long way round the north (captive nisser, a pocket behind it)
        Nisselejren      dwelling: nisse, where the two ways meet again
        Gavelageret      weekly gold (watermill kind), in Nisselejren's clearing
        Kanetyvene       guard in the dead end south of Nisselejren, before the overturned sleigh
        Værkstedsporten  the gate guard
        Bukkefolden      dwelling: julebuk, in the clearing behind the gate
        Grantyvene       hidden: grimlinger in the firs, on the last leg past Gavepakkerne
        Gavepakkerne     the packing nisser, early in the last leg (the main path): no fight,
                         they join (a quest_giver on the trail, so every way steps on it)
        Livvagterne      guard in the last leg, a gift behind them
        Grimlingekongen  the boss, in the one cut to Julemandens værksted

finish() and check() below prove: every site is reachable; with both bridges shut
nothing east of the river is, and each bridge alone still crosses; each pocket is a
dead end; every open cell is snow (or a bridge). The story (triggers, encounters,
campaign.json) comes from scripts/chapter_jul_story.py, whose check proves the chokes.

Usage:  python3 scripts/gen_chapter_jul.py [--out DIR] [--sketch]   (default data/maps)
        (scripts/gen_chapter1.py runs this too, so verify.sh's drift stage covers it)
"""
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_chapter1 as gen  # noqa: E402  (Land and the hex helpers)
from gen_chapter1 import at, clump, dist, nbrs, reach, row  # noqa: E402

STEM = "jul_1_julenat"
SNOW_COST = 1.0            # the whole map is snow, so snow is the normal going here
SEED = 2412

# Names the story script uses (one place, so a rename is one edit).
HOME = "Nissehytten"
NISSE_HOME = "Nisseboet"
GOAT_STABLE = "Bukkestalden"
SNOW_FORT = "Snefortet"
SIGN = "Vejskiltet"
WORKSHOP = "Julemandens værksted"
MEADOW = "Vestengen"              # not an object: the west meadow's name in the story
ICE_CAVE = "Isgrotten"
NISSE_CAMP = "Nisselejren"
CHEST = "Julemandens pengekiste"   # weekly gold at home (engine: ObjType::Mill, kind "watermill")
STORE = "Gavelageret"              # weekly gold where the two ways meet
WEEKLY = "watermill"               # the engine's weekly gold site; its art and amount are the engine's
GOAT_FOLD = "Bukkefolden"
G_FIRST = "Gavetyvene"
G_COAL = "Kulsvierne"
G_ICE = "Isvogterne"
G_WAND = "Stjernetyvene"
G_BRIDGE = "Den gamle bro"
G_ICEBRIDGE = "Isbroen"
G_SHORT = "Den smalle kløft"
G_LONG = "Kuldyngen"
G_GATE = "Værkstedsporten"
G_GUARD = "Livvagterne"
G_FISH = "Isfiskerne"            # optional: a dead end off the short way, at the frozen lake
G_SLEIGH = "Kanetyvene"          # optional: the dead end south of Nisselejren, before the sleigh
A_WEST = "Granerne ved stien"    # hidden ambush: the lower way from Nissehytten to Vestengen
A_EAST = "Grantyvene"            # hidden ambush: the last leg, between Gavepakkerne and Livvagterne
HIDDEN = (A_WEST, A_EAST)        # guard objects the encounters file marks "hidden": nobody sees them
PACKERS = "Gavepakkerne"         # main path: early in the last leg, before Livvagterne; friends
G_KING = "Grimlingekongen"
P_SACK = "Tabt gavesæk"          # in the trail behind the first guard, before the stable
P_MEADOW = "Glemt gave"          # in the meadow, free
P_ICICLES = "Istapper"           # crystals behind Kulsvierne
P_COAL = "Kulsviernes bytte"     # a gift behind Kulsvierne
P_CAVE = "Løse iskrystaller"     # crystals beside Isgrotten
P_STARS = "Stjernetyvenes sæk"   # a gift behind Stjernetyvene
P_ROAD = "Tabte gaver"           # on the road just past the old bridge
P_FIRE = "Forladt bål"           # dead end south of the first clearing
P_CAPTIVE = "Julemandens pung"   # the pocket behind Kuldyngen
P_SLEIGH = "Væltet kane"         # dead end south of the second clearing
P_GATE = "Gaver i sneen"         # in the clearing behind the gate
P_GUARD = "Kongens gavebunke"    # behind Livvagterne, before the king
WEST_SITES = (HOME, NISSE_HOME, CHEST, SNOW_FORT, ICE_CAVE, GOAT_STABLE, G_FIRST, G_COAL, G_ICE, G_WAND, A_WEST,
              P_SACK, P_MEADOW, P_ICICLES, P_COAL, P_CAVE, P_STARS)
GIFT = "gave"                    # pickup kind: a wrapped present (Godot draws it; the engine pays what
                                 # the encounters file says, as for any pickup kind)


class SnowLand(gen.Land):
    """A Land whose open ground is snow at normal move cost."""

    def trail(self, waypoints, width=1, ground="snow", sides=None):
        return super().trail(waypoints, width, ground, sides)

    def pocket(self, name, junction, waypoints, room=0, ground="snow"):
        return super().pocket(name, junction, waypoints, room, ground)

    def clearing(self, center, radius=1, ground="snow"):
        return super().clearing(center, radius, ground)

    def beside(self, center, k=0):
        """The k-th cell of a clearing round center that no trail's centre line uses."""
        free = sorted(c for c in nbrs(center) if c in self.trail_cells and c not in self.centre
                      and c not in self.locked)
        assert len(free) > k, f"{self.stem}: no free cell beside {center}"
        return free[k]

    def to_json(self):
        m = super().to_json()
        for t in m["tiles"]:
            if t["terrain"] == "snow" and not t.get("road"):
                t["moveCost"] = SNOW_COST
        return m


def julenat():
    L = SnowLand("Julenat", STEM, SEED, (-30, 24), (-14, 14))

    def inside(q, y, n):
        x = 0.866 * q + 2.5
        return (x / 22.5) ** 2 + (y / 12.4) ** 2 < 1.0 + 0.1 * (n - 0.5)

    L.fill(inside, lambda q, y, n: "forest")

    # The river: north to south across the whole land, bending west; two bridges.
    bridge, ice_bridge = at(-8, 1), at(-7, -7)
    bq, br = bridge
    iq, ir = ice_bridge
    L.stream([at(-6, -15), (iq, ir - 2), (iq, ir - 1), ice_bridge, (iq, ir + 1), (bq, br - 3), (bq, br - 1), bridge,
              (bq, br + 1), (bq, br + 3), at(-9, 8), at(-10, 15)], [bridge, ice_bridge])
    near, far = (bq - 1, br), (bq + 1, br)
    ice_near, ice_far = (iq - 1, ir), (iq + 1, ir)
    south = lambda c, k: (c[0], c[1] + k)
    north = lambda c, k: (c[0], c[1] - k)

    # ── part 1: west of the river ──
    start = at(-15, 3)
    L.clearing(start, 1)
    fork = at(-11, 1)
    L.trail([start, at(-13, 2), fork], width=2)
    L.trail([fork, near, bridge, far], width=1)
    # North of the fork: one trail to the stable's room (check() proves the guard holds it),
    # and on from the room north-east to the ice bridge.
    stable = L.trail([fork, at(-10, -2), at(-11, -5.5)], width=1)[-1]
    L.clearing(stable, 1)
    L.trail([stable, ice_near, ice_bridge, ice_far], width=1)
    # West: the big meadow, reached by two ways from home (a loop: no fight on either).
    meadow = at(-22, 2)
    L.clearing(meadow, 2)
    upper = L.trail([start, at(-17, 0.5), at(-19, 0.5), meadow], width=2)
    lower = L.trail([start, at(-17, 5.5), at(-19, 5), meadow], width=1)
    # North of the meadow: the ice cave behind its guard.
    cave = at(-23, -5)
    cave_line = L.trail([north(meadow, 2), north(meadow, 3), at(-23, -3), cave], width=1)
    L.clearing(cave, 1)
    # South of the meadow: a dead end with a room (Kulsvierne hold its mouth).
    coal_end = L.pocket("coal", south(meadow, 2), [south(meadow, 3), at(-21, 6), at(-20, 7.5)], room=1)
    coal_line = gen.route(L.tiles, south(meadow, 2), coal_end)
    # North of the loop's upper way: the star thieves and their room.
    stars_from = upper[len(upper) // 2]
    stars = L.trail([stars_from, at(-18, -2), at(-17, -4), at(-17, -6)], width=1)
    L.clearing(stars[-1], 1)

    # ── beyond the river ──
    first = at(-4, 1)                      # the first clearing: the sign
    road_in = L.trail([far, at(-6, 1.5), first], width=1)
    L.clearing(first, 1)
    second = at(7, 0)                      # where the two ways meet again: Nisselejren
    L.clearing(second, 1)
    short = L.trail([first, at(-1, 1.5), at(2, 0.5), at(5, 0.5), second], width=1)
    long_a = L.trail([first, at(-3, -3), at(-1, -5.5), at(2, -6.5)], width=1)
    long_b = L.trail([long_a[-1], at(5, -6.5), at(8, -4.5), at(8, -2), second], width=1)
    L.trail([ice_far, at(-4, -6.5), at(-1, -5.5)], width=1)          # the ice bridge lands on the long way
    # Behind Kuldyngen's own cell: a short cut north-west (check() proves the guard holds it).
    captive = L.trail([long_a[-1], at(2, -8.5), at(0, -8.5)], width=1)[-1]
    # Two dead ends, each leaving its clearing straight south (a pocket that leaves a
    # clearing along a hex axis touches no other cell of it, so it is a true dead end).
    fire = L.pocket("fire", south(first, 1), [south(first, 2), at(-4, 4.5), at(-2, 6.5)])
    # Off the short way, west of the kløft: a dead end down to the frozen lake's shore.
    fish = L.pocket("fish", short[3], [at(0, 2.5), at(1, 4)])
    sleigh = L.pocket("sleigh", south(second, 1), [south(second, 2), at(8, 3.5), at(10, 5.5)])
    # The gate, the clearing behind it (Bukkefolden), then the last leg: south-east round
    # to the king's guard, and north up the one cut to the workshop.
    gate, third = at(10, -1), at(13, -0.5)
    L.trail([second, gate, third], width=1)
    L.clearing(third, 1)
    leg = L.trail([third, at(14, 2.5), at(15, 4.5), at(17, 5), at(19, 3.5), at(19, 1.5)], width=1)
    king, shop = at(19, -1.5), at(19, -4.5)
    last = L.trail([leg[-1], king, shop], width=1)
    L.clearing(shop, 1)

    # ── sites ──
    L.place("quest_giver", HOME, L.beside(start, 0), exact=True)
    L.place("dwelling", NISSE_HOME, L.beside(start, 0), 0, "nisse", exact=True)
    L.place("mill", CHEST, L.beside(start, 0), 0, WEEKLY, exact=True)
    north_line = gen.route(L.tiles, fork, stable)
    L.place("guard", G_FIRST, north_line[len(north_line) // 2], exact=True)
    L.place("dwelling", GOAT_STABLE, L.beside(stable, 0), 0, "julebuk", exact=True)
    L.place("pickup", P_SACK, north_line[-3], 0, GIFT, exact=True)      # in the trail: found on the way in
    L.place("dwelling", SNOW_FORT, L.beside(meadow, 0), 0, "snebold_nisse", exact=True)
    L.place("pickup", P_MEADOW, L.beside(meadow, 0), 0, GIFT, exact=True)
    L.place("guard", G_ICE, cave_line[2], exact=True)
    L.place("crystal_mine", ICE_CAVE, cave, exact=True)
    L.place("pickup", P_CAVE, L.beside(cave, 0), 0, "crystal", exact=True)
    L.place("guard", G_COAL, coal_line[2], exact=True)
    L.place("pickup", P_ICICLES, coal_end, 0, "crystal", exact=True)
    L.place("pickup", P_COAL, L.beside(coal_end, 0), 0, GIFT, exact=True)
    L.place("guard", G_WAND, stars[len(stars) // 2], exact=True)
    L.place("pickup", P_STARS, stars[-1], 0, GIFT, exact=True)
    L.place("guard", G_BRIDGE, far, exact=True)
    L.place("guard", G_ICEBRIDGE, ice_far, exact=True)
    L.place("pickup", P_ROAD, road_in[len(road_in) // 2], 0, GIFT, exact=True)
    L.place("quest_giver", SIGN, L.beside(first, 0), exact=True)
    L.place("pickup", P_FIRE, fire, 0, "campfire", exact=True)
    L.place("guard", G_SHORT, short[len(short) // 2], exact=True)
    L.place("guard", G_LONG, long_a[-1], exact=True)
    L.place("pickup", P_CAPTIVE, captive, 0, GIFT, exact=True)
    L.place("dwelling", NISSE_CAMP, L.beside(second, 0), 0, "nisse", exact=True)
    L.place("mill", STORE, L.beside(second, 0), 0, WEEKLY, exact=True)
    L.place("pickup", P_SLEIGH, sleigh, 0, GIFT, exact=True)
    sleigh_line = gen.route(L.tiles, second, sleigh)
    L.place("guard", G_SLEIGH, sleigh_line[len(sleigh_line) // 2], exact=True)
    L.place("guard", G_FISH, fish, exact=True)
    L.place("guard", G_GATE, gate, exact=True)
    L.place("dwelling", GOAT_FOLD, L.beside(third, 0), 0, "julebuk", exact=True)
    L.place("pickup", P_GATE, L.beside(third, 0), 0, GIFT, exact=True)
    L.place("quest_giver", PACKERS, leg[len(leg) // 5], exact=True)
    L.place("guard", A_EAST, leg[len(leg) // 2], exact=True)        # hidden: the encounters file says so
    L.place("guard", G_GUARD, leg[(4 * len(leg)) // 5], exact=True)
    L.place("guard", A_WEST, lower[len(lower) // 2], exact=True)    # hidden
    L.place("pickup", P_GUARD, leg[-1], 0, GIFT, exact=True)
    L.place("guard", G_KING, king, exact=True)
    L.place("quest_giver", WORKSHOP, shop, exact=True)
    L.finish(start)

    # ── scenery in the walls: peaks behind the workshop, one frozen lake ──
    open_cells = {c for c, t in L.tiles.items() if gen.TERRAIN[t][0]}
    for c, t in list(L.tiles.items()):
        if t != "forest":
            continue
        q, y = c[0], row(c)
        if q >= 9 and y < -3.5 and clump(*c, SEED + 11) > 0.5 and not any(n in open_cells for n in nbrs(c)):
            L.tiles[c] = "mountain"
        elif ((0.866 * q - 2.2) / 3.4) ** 2 + ((y - 4.8) / 2.0) ** 2 < 1.0:
            L.tiles[c] = "lake"

    L.bridge, L.ice_bridge, L.far = bridge, ice_bridge, far
    L.upper_cut = frozenset({upper[len(upper) // 2], *nbrs(upper[len(upper) // 2])})   # a cut across the upper way
    L.chokes = {G_GATE: WORKSHOP, G_GUARD: WORKSHOP, G_KING: WORKSHOP}
    check(L)
    return L


def check(L):
    """What the brief asks of the land itself (the story's check adds the chokes by guard)."""
    cell = {o["name"]: (o["q"], o["r"]) for o in L.objects}
    seen = reach(L.tiles, L.start)
    for name, c in cell.items():
        assert c in seen, f"{L.stem}: {name} cannot be reached"
    # The two bridges are the only crossings: shut both and nothing east of the river is
    # reachable; shut either one and the other still crosses.
    west = reach(L.tiles, L.start, frozenset({L.bridge, L.ice_bridge}))
    east_sites = {n for n, c in cell.items() if c not in west}
    assert east_sites == set(cell) - set(WEST_SITES), \
        f"{L.stem}: the river does not split the map where it should ({sorted(east_sites ^ (set(cell) - set(WEST_SITES)))})"
    for b in (L.bridge, L.ice_bridge):
        assert cell[WORKSHOP] in reach(L.tiles, L.start, frozenset({b})), f"{L.stem}: one bridge alone does not cross"
    # (A guard holds its own cell and the six round it: its zone of control.)
    zone = lambda *gs: frozenset(c for g in gs for c in (cell[g], *nbrs(cell[g])))
    # Each bridge guard closes its own bridge: with the other bridge shut, nothing east is reachable past it.
    for g, other in ((G_BRIDGE, L.ice_bridge), (G_ICEBRIDGE, L.bridge)):
        got = reach(L.tiles, L.start, frozenset({cell[g], other}))
        assert not any(cell[n] in got for n in east_sites - {g}), f"{L.stem}: a way past {g} on its own bridge"
    # What lies behind which guard.
    behind = ((G_FIRST, (GOAT_STABLE, P_SACK, G_ICEBRIDGE)), (G_ICE, (ICE_CAVE, P_CAVE)),
              (G_COAL, (P_ICICLES, P_COAL)), (G_WAND, (P_STARS,)), (G_LONG, (P_CAPTIVE,)),
              (G_GUARD, (P_GUARD, G_KING)), (G_SLEIGH, (P_SLEIGH,)), (G_GATE, (PACKERS,)))
    for guard, prizes in behind:
        shut = reach(L.tiles, L.start, zone(guard) | (frozenset({L.bridge}) if guard == G_FIRST else frozenset()))
        for p in prizes:
            assert cell[p] not in shut, f"{L.stem}: {p} can be reached round {guard}"
    # The meadow is open: Snefortet and its gift are reached from home without any fight.
    guards = {o["name"] for o in L.objects if o["type"] == "guard"}
    free = reach(L.tiles, L.start, zone(*guards))
    for n in (HOME, NISSE_HOME, CHEST, SNOW_FORT, P_MEADOW):
        assert cell[n] in free, f"{L.stem}: {n} is not free to reach from the start"
    # The optional fights stand in dead ends: the workshop is reached without passing them.
    for g in (G_FISH, G_SLEIGH):
        assert cell[WORKSHOP] in reach(L.tiles, L.start, zone(g)), f"{L.stem}: {g} is not optional"
    # The packing nisser stand on the last leg's trail itself: no way to the workshop misses them.
    assert cell[WORKSHOP] not in reach(L.tiles, L.start, frozenset({cell[PACKERS]})), \
        f"{L.stem}: a way to the workshop round {PACKERS}"
    # The hidden ambushes. West: on the lower way's one-hex trail, so with the upper way cut
    # the meadow is out of reach past it (every walk along the lower way steps on it). East:
    # on the last leg, which every way to the workshop takes.
    meadow = cell[SNOW_FORT]
    assert meadow not in reach(L.tiles, L.start, L.upper_cut | {cell[A_WEST]}), f"{L.stem}: a way along the lower way round {A_WEST}"
    assert cell[WORKSHOP] not in reach(L.tiles, L.start, frozenset({cell[A_EAST]})), f"{L.stem}: a way to the workshop round {A_EAST}"
    # Two ways east after the bridges: either middle guard alone can be walked round, both cannot.
    for g in (G_SHORT, G_LONG):
        assert cell[WORKSHOP] in reach(L.tiles, L.start, zone(g)), f"{L.stem}: no way round {g}"
    assert cell[WORKSHOP] not in reach(L.tiles, L.start, frozenset({cell[G_SHORT], cell[G_LONG]})), \
        f"{L.stem}: a third way east"
    for g in (G_GATE, G_GUARD, G_KING):
        assert cell[WORKSHOP] not in reach(L.tiles, L.start, frozenset({cell[g]})), f"{L.stem}: a way round {g}"
    # No site stands in a guard's zone of control (next to a guard), so no fight starts by surprise.
    for n, c in cell.items():
        for g in guards - {n}:
            assert dist(c, cell[g]) > 1, f"{L.stem}: {n} stands next to the guard {g}"
    # Snow everywhere one can walk; the bridges are the only other open tiles.
    for c, t in L.tiles.items():
        assert not gen.TERRAIN[t][0] or t in ("snow", "bridge"), f"{L.stem}: open {t} at {c}"
    L.west_open = sum(1 for c in west if gen.TERRAIN[L.tiles[c]][0])


def sketch(L):
    """The map as text: two text rows per screen row, one column per q."""
    mark = {"forest": "^", "mountain": "A", "lake": "~", "river": "=", "bridge": "H", "snow": "."}
    obj = {(o["q"], o["r"]): o for o in L.objects}
    letters, legend, grid = iter("abcdefghijklmnopqrstuvwxyz0123456789BCDEFGIJKLMNOPQRSTUVWXYZ"), [], {}
    for c, t in L.tiles.items():
        ch = mark[t]
        if c == L.start:
            ch = "@"
        if c in obj:
            ch = next(letters)
            legend.append(f"  {ch} = {obj[c]['name']} ({obj[c]['type']}{' ' + obj[c]['kind'] if obj[c].get('kind') else ''}) at {list(c)}")
        grid[(c[0], round(2 * row(c)))] = ch
    qs, ys = [k[0] for k in grid], [k[1] for k in grid]
    lines = ["".join(grid.get((q, y), " ") for q in range(min(qs), max(qs) + 1)).rstrip()
             for y in range(min(ys), max(ys) + 1)]
    return "\n".join(lines + [f"  @ = start at {list(L.start)}; H = the bridges at {list(L.bridge)} and {list(L.ice_bridge)}; "
                              "^ forest, A mountain, ~ lake, = river, . snow"] + sorted(legend, key=lambda s: s[2]))


def write(out):
    land = julenat()
    m = land.to_json()
    path = Path(out) / f"{land.stem}.json"
    path.write_text(json.dumps(m, indent=2, ensure_ascii=False) + "\n")
    walk_n = sum(1 for t in m["tiles"] if t["passable"])
    qs = [t["q"] for t in m["tiles"]]
    print(f"Wrote {path.name}: {len(m['tiles'])} tiles ({walk_n} walkable, all snow at move cost {SNOW_COST}), "
          f"{len(m['objects'])} objects, {max(qs) - min(qs) + 1} columns wide, radius {m['radius']}; "
          f"{land.west_open} of them west of the river; the bridges at {list(land.bridge)} and "
          f"{list(land.ice_bridge)} are the only crossings")
    return land


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    ap.add_argument("--out", type=Path, default=gen.ROOT / "data" / "maps")
    ap.add_argument("--sketch", action="store_true", help="also print the map as text")
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    land = write(args.out)
    if args.sketch:
        print(sketch(land))


if __name__ == "__main__":
    main()
