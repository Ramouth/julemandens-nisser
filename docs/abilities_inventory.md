# Abilities, skills and effects: what exists (2026-11-16)

Rewritten when battle abilities became data. The 2026-10-08 inventory described four ad hoc
mechanisms; the battle half of that is now one system. Facts from the working tree (the
ability engine is uncommitted at the time of writing); line numbers drift.

## The short version

| | Where it lives | State |
|---|---|---|
| Battle abilities (auras, statuses, obstacles, push and pull) | `data/abilities.json`, schema in `src/combat/Ability.h` | **data** |
| Special-character classes (stats, growth, price, level tree) | `data/sc_classes.json`, same schema file | **data** |
| Unit traits (lone_wolf, renown, strike_and_return, rabid ...) | tag in `data/units.json`, rule in C++ by name | **hard-coded** |
| reckless, bodyguard, witch_knife | C++ | **hard-coded** |
| Companion map abilities (Drillmaster, Eagle Eye ...) | `Specials.cpp` `abilitiesOf`, keyed by companion id | **hard-coded** |
| Hero path tree | `data/hero_tree.json` | data (own effect keys, not this system) |
| Items and buildings | stat bonuses summed army-wide | data (cannot grant an ability) |
| 11 unit tags, `spells.json`, `artifacts.json` | data only | **dead**: nothing reads them |

## 1. Battle abilities: data

One file, `data/abilities.json`. An ability is `active`, `passive` or `aura`, and is a list
of effects built from seven primitives. Nothing else exists; a design that needs more is a
request to the engine, not a new field.

| Primitive | What it does |
|---|---|
| `aura` | friends or foes within a radius get attack, defence, speed or damage dealt (%). Never its own bearer. |
| `status` | the same stats plus movement, for a number of the target's turns. One stack, an area, or everyone near the caster. |
| `place_obstacle` | an obstacle kind from `combat_layouts.json` on an empty hex: one hex, or a line down the column. |
| `clear_obstacle` | removes the obstacle on the target hex. |
| `push` / `pull` | moves a stack along the line from the caster. Stops at the edge, an obstacle or a stack. No damage, no reaction strikes. |
| `opportunity_strike` | passive: once per round, strikes an enemy stepping out of reach. |

Rules that hold for every ability:
- **Auras do not stack.** Per stat, the strongest bonus and the strongest penalty in range apply.
- **A status cast again refreshes**, it does not stack. Different statuses follow the aura rule.
- **An aura and a status do add** to each other (and to renown and to a character's own stats).
- **Growth with level** is `min_level` on an effect: one ability gets stronger as its
  character levels. An aura lists its stronger value again; a status or a push lists what is
  added on top (two effects of one cast make one status).
- Active abilities take `range`, `cooldown`, `unengaged`, `ends_turn` and an optional die `roll`.
- The battle AI (`CombatAI`) uses every active ability and values auras when it moves.
- Every load error names the file, the entry and the field.

**Not built:** hazard hexes (ground that costs extra movement) and strike variants (an
ability that is itself an attack). Damage, healing and summoning are not primitives either.

**The file today (27 abilities):** `binding_thread` and `opportunity_strike` (the engine's
built-in definitions, copied unchanged: with no file at all the engine still has these two),
plus 25 for the eight skirmish classes. A branch may grant more than one ability, and an
aura may come from a branch:

- `breach` (aura, Coedwr's Pathbreaker branch, granted beside `break_path`): every enemy
  standing next to him has -2 defence, -3 from level 4.
- `undermine` (active, Tekton's Sapper branch, granted beside `pull_down`): one enemy within
  2 hexes has -3 defence for 2 turns, -4 from level 4; does not end his turn; rests 2 turns.

**Who gets an ability:**
- a class, through its tree in `sc_classes.json`;
- a unit, when an id in its `units.json` `abilities` list is also an ability id
  (Ushari: `binding_thread`; Maerwen: `opportunity_strike`);
- a unit with the older `"aura": {radius, defense}` field (Ushari +3, Drest +2): the engine
  turns it into an aura ability on load. Same rules as any aura.

## 2. Special-character classes: data

`data/sc_classes.json`: eight classes, one per style (defender, changer, booster, displacer)
for the Cruths and for the Symmachy. See `docs/proposals/skirmish_classes.md`.

- A **style** is how a class plays. No rule depends on it; the class is the faction's own.
- A class has base stats, growth per level, a hire cost, upkeep, a top level, and a tree: at
  most one node per level, a node may hold one two-way choice, and a later node may need a branch.
- In battle a class character is a companion: one figure, guarded by the stack beside it,
  hunted by the enemy AI.
- The five story companions (Ushari, Kharim, Maerwen, Aldren, Drest) are still units in
  `units.json`, not classes. They were not changed.

## 3. Still hard-coded

**Unit traits read by name in the battle code:**

| Tag | Units | Effect |
|---|---|---|
| lone_wolf | woad_runner, painted_blade | +25% damage with no friendly stack adjacent |
| strike_and_return | woad_runner, gododdin_rider | after walk-and-strike, returns to its start hex |
| renown / great_renown | painted_blade, gododdin_rider / teulu | +2 / +4 attack per enemy stack destroyed, this battle |
| rabid | rabid_hound | 10% bite per landed hit on player troops |
| witch_knife | ushari | her melee knife: physical, where her shots are magical |
| reckless | aldren | the AI plays his turns even in the player's army: charges, chops through obstacles |
| no_retaliation, readied_shot, no_melee_penalty | no unit | in the engine, unused as tags |

**Bodyguard** is not a tag: any companion (story unit or class character) standing next to
a friendly stack has half of each melee blow taken by that stack. Rule in `CombatEngine`.

**Why these three stayed in C++** (reckless, bodyguard, witch_knife): none is expressible with
the seven primitives. Reckless is an AI behaviour, bodyguard redirects damage, the knife is a
second attack type. They move to data only if the engine grows primitives for them.

**Interaction worth knowing:** lone_wolf counts a special character as a friendly stack. A
character standing next to a woad runner switches its +25% off. The Cruth classes are built
around this (wide auras, long reach).

**Companion map abilities** (`Specials.cpp` `abilitiesOf`): unchanged, a C++ list by companion id.

| Companion | Map abilities (code) | Battle |
|---|---|---|
| Ushari | L1 Drillmaster +1 move, L3 Eagle Eye +2 sight, L5 Warlord +50% guard gold, L8 Legend of the Sands +2 move | Binding Thread (data), knife, +3 defence aura |
| Kharim | L1 Old Maps +1 sight, L3 Surveyor +1 move, L5 Deep Reading +2 sight | none |
| Maerwen | L1 Heron's Patience (text only), L3 Lowland Roads +1 move | opportunity_strike (data) |
| Aldren | none | reckless |
| Drest | none | +2 defence aura |

They lapse when the companion is wounded (3 days), unpaid for 3 days, or stationed in a
town. There is no active map ability: no "use" command on the map.

**Map statuses:** bitten (cured by ending a day in a town you hold), wounded companion
(3 days), unpaid companion (sulks at 3 days, leaves at 7). Three cure rules, none in data.
"Ushari cures rabies" still has no home: the ability system is battle-only.

## 4. Other data systems (unchanged)

- **Hero paths** (`data/hero_tree.json`): Marshal, Siegemaster, Quartermaster, 9 nodes each,
  levels 2 to 10. Effect keys: fieldworks, tactics, attack, defense, moves, sight, gold,
  growth, readied_shot. The Veined wildcard path has 4 nodes without effects.
- **Items:** 16, attack / defence / speed only, applied to troops, not companions. 3 cursed.
  Keepsakes are readable and have no effect. No item grants an ability.
- **Buildings, items, path nodes and morale** are summed into one army-wide bonus.

## 5. Dead

- **Unit tags nothing reads (11):** undead, flying, curse_strike, poison_strike,
  magic_resistance, large_creature, raise_dead, aura_of_decay, incorporeal, chain_lightning,
  no_retaliation_cap. The unit descriptions promise their effects; in play they do nothing.
  (`no_retaliation_cap` on ancient_guardian looks like a typo for `no_retaliation`: the
  guardian does retaliate.)
- **`data/spells.json`:** 5 spells, nothing casts them, no mana.
- **`data/artifacts.json`:** no loader.
- **Legacy `SCDef` tree:** old SDL path only. `sc_classes.json` replaces the idea.

## 6. Overlaps that remain

- **"Curse" means four things:** Binding Thread, cursed items, the dead `curse_strike` tag and
  the dead spell `curse_of_khepri`.
- **Readied shot** has three sources: the Siegemaster path, the Marksmen's Tower, the unit tag.
- **Two ways to write an aura:** the ability file, and the unit field `"aura"`. Same engine
  rule; the unit field could be retired by giving Ushari and Drest aura abilities by id.
- **Unit traits and abilities are two systems.** A trait like lone_wolf cannot be granted by
  a class tree, and an ability cannot express it.
