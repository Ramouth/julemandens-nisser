# Skirmish classes: eight special characters (proposal, second pass)

Status: draft for the user. Data: `data/sc_classes.json`, `data/abilities.json`. Every name,
number and price is a placeholder. Nothing here is decided.

Four styles, one class per style per faction. Signature at level 1, one choice at level 2,
stronger in the chosen direction up to level 5. Idea: **the Cruths reach, the Symmachy stand
together** (wide thin effects against tight strong ones).

## The eight

| Faction, style | Name | At level 1 | Level-2 choice | Price |
|---|---|---|---|---|
| Cruths, Defender | **Tarian** | Friends within 2 hexes: +2 defence, always | *Far Shield*: you pick a friend within 4, +3 defence for 2 turns. Or *Baleful Paint*: enemies within 2, -2 attack, always | 1,150 |
| Cruths, Booster | **Carnyx** | Friends within 2 hexes: +20% damage, always | *Blood Call*: you pick a friend within 4, +4 attack for 2 turns. Or *Fleet Call*: friends within 2, +2 speed and 1 hex further for 1 turn; he still acts | 1,100 |
| Cruths, Changer | **Coedwr** | 2 trees on a hex within 4 and the hex below it (block the way and shots, 60 hit points) | *Grove*: 3 trees in a row, within 4. Or *Pathbreaker*: removes an obstacle within 3; enemies next to him -2 defence; +2 attack | 900 |
| Cruths, Displacer | **Bachwr** | Pulls an enemy within 6 hexes 2 hexes toward him; it has -3 defence for 2 turns | *Hamstringer*: an enemy within 3, -2 speed and 2 hexes less for 2 turns. Or *Flinger*: throws an adjacent enemy 2 hexes back | 1,450 |
| Symmachy, Defender | **Hypaspist** | Friends next to him: +3 defence, always | *Wall*: friends next to him, another +2 defence for 2 turns. Or *Sentinel*: strikes an enemy that walks away from him; +2 attack | 200 |
| Symmachy, Booster | **Auletes** | Friends next to him: +3 attack, always | *Paean*: friends next to him, +15% damage for 2 turns; he still acts. Or *Cadence*: friends next to him, +2 speed, always | 150 |
| Symmachy, Changer | **Tekton** | Barricade 2 hexes long within 2 (blocks the way and shots, 40 hit points) | *Staker*: stakes within 3 that shots pass over. Or *Sapper*: removes an obstacle within 2; an enemy within 2, -3 defence for 2 turns, he still acts; +2 defence | 100 |
| Symmachy, Displacer | **Promachos** | Drives an adjacent enemy 2 hexes straight back | *Long Spear*: the same from 2 hexes away. Or *Close Ranks*: pulls a friend within 4 two hexes toward him, +2 defence for 2 turns; he still acts | 400 |

## Worth beside three armies (level 1, `skirmish_13x7`, computer on both sides)

Worth = gold of extra troops that makes an even fight against the same army plus the
character (`battle_sim worth`, 200 battles each way per step, 5 searches; mean, lowest..highest).
Price = the middle of the three values, rounded to 50.

- **Low** (about 3,500): Cruths 42 woad runners, 10 slingers, 2 painted blades (3,510). Symmachy 35 levy spearmen, 10 desert archers, 2 armoured warriors (3,510).
- **One week** (14/8/6/4/2 of tiers 1 to 5): Cruths 7,050. Symmachy 7,140.
- **Three weeks** (42/24/18/12/6): Cruths 21,150. Symmachy 21,420.

| | Low | One week | Three weeks | Price |
|---|---|---|---|---|
| Tarian | 209 (200..245) | 1,153 (1,135..1,180) | 2,262 (2,175..2,390) | 1,150 |
| Carnyx | 108 (90..135) | 1,082 (1,070..1,090) | 1,575 (1,500..1,655) | 1,100 |
| Coedwr | 103 (90..155) | 1,016 (980..1,025) | 900 (875..980) | 900 |
| Bachwr | 263 (245..290) | 1,428 (1,410..1,455) | 3,328 (3,265..3,370) | 1,450 |
| Hypaspist | 204 (200..220) | 394 (220..450) | 40 (0..50) | 200 |
| Auletes | 110 (100..150) | 170 (170..170) | 136 (0..220) | 150 |
| Tekton | 90 (50..100) | 136 (100..170) | 0 (0..0) | 100 |
| Promachos | 410 (370..420) | 500 (450..550) | 196 (50..380) | 400 |

Read with care. (1) The same character is worth ten times more beside a big Cruth army than
beside a small one, so no single price is fair at every budget. (2) With the level-1 ability
taken away, the one-week worth barely moves (Tarian 1,135, Carnyx 995, Coedwr 1,010, Hypaspist
417, Auletes 123, Tekton 170, Promachos 517): the computer is paying for an extra body, not
for the ability. Only the new Drag Out shows clearly (1,200 without, 1,428 with). (3) The
computer plays these characters, not a person.

## What changed in this pass, and why

- **Wording.** Every class, branch and ability now says what, to whom, how far, how long, with the number. Branch text agrees with the ability it grants (Far Shield: "you pick").
- **Drag Out** was never used (0.02 per battle). Now range 6 (was 3) and the pulled enemy has -3 defence for 2 turns. Used 0.7 to 1.2 per battle; one-week worth 1,195 to 1,428. Range 6 alone, or the status at range 5, changed nothing.
- **Call Thicket** grows 2 trees (was 1); **Grove** 3 (was 2), range 4. Use 0.1 to 0.3 (0.6 in small armies). Worth unchanged.
- **Pathbreaker** also gets *Breach* (enemies next to him -2 defence). **Sapper** also gets *Undermine* (see table). Both keep "remove an obstacle", which is still unused on an empty field. Worth gain is inside the noise (Pathbreaker 1,069 to 1,117; Sapper 170 to 232).
- **Close Ranks** no longer ends his turn and gives the pulled friend +2 defence. Used 1.0 to 1.5 per battle (was 0.07). Worth unchanged (610 to 600). With the status but still ending his turn it got worse (533): the computer pulls friends out of fights.

## Open questions

1. **One price or a price per budget?** At these prices a Cruth character is a third of a 3,500 army and worth about 200 there. Options: (a) keep the middle value, as now; (b) price at the low-army value (100 to 400) so small skirmishes use them; (c) one flat price for all eight.
2. **Symmachy characters are worth almost nothing in big armies** (0 to 200 beside three weeks). Options: widen their auras to 2 hexes; raise numbers; or wait for a person to play them.
3. **Drag Out at range 6** reaches half the field. Keep, or shorter range with a stronger effect?
4. **Breach and Undermine** are new abilities and names. Keep them, pick other effects, or leave the two "remove" branches as pure counter-picks?
5. **Close Ranks as a free action**: wanted, or should it cost the turn?
6. **Faction names on screen**: "Cruths" and "Symmachy" for now. Other names (for example "Ivory Compact")?
7. Carried over: standing-stone obstacle with new art; names as titles or as people; can gold buy levels (only level 1 is priced); upkeep.
