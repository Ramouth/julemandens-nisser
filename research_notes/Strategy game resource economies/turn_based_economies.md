# Turn-based strategy resource economies outside HoMM3: resource count, upkeep, revival, surplus, competitive practice

Evidence labels used below:
- **[data]** game rules or numbers from a wiki, manual-style guide or official site
- **[dev]** statement by a developer or designer
- **[press]** review, interview write-up or named-author analysis
- **[player]** anonymous forum, Steam or Reddit opinion
- **(page read)** I opened the page itself. **(search summary)** I only saw the search engine's extract of the page; wording and attribution to the exact URL are less certain and should be re-checked before being quoted in a final report.

## 1. Songs of Conquest: resources, troop caps, developer reasoning, reception

### Takeaway
Songs of Conquest keeps a HoMM-sized resource list (gold, wood, stone plus three rare resources) but moves the binding constraint from gold to per-stack size caps and army slots, with research upgrades to those caps acting as the late-game sink. I found no developer statement explaining the resource count or the caps; the reasoning below comes from press and player analysis, not from Lavapotion.

### Cited Findings
- [data] Six resources: gold, wood and stone for basic structures; glimmerweave, ancient amber and celestial ore mostly for medium and large buildings and research, with some units also needing small amounts (search summary) — [Gamepressure: Research and resources](https://www.gamepressure.com/songs-of-conquest/research-and-resources/z0fc70)
- [data] Guides advise holding at least one ancient amber and one celestial ore source because even basic units can need them (search summary) — [Gamepressure: Best units](https://www.gamepressure.com/songs-of-conquest/best-units/zf1146c)
- [data] Both stack size and the number of stacks a wielder commands are capped (search summary) — [gameplay.tips strategy guide](https://gameplay.tips/guides/songs-of-conquest-strategy-basic-guide-stack-size.html)
- [data] Caps are per unit type; low-tier troops have high caps and high-tier troops low caps; described as preventing a doomstack (secondary summary, not a developer explanation; search summary) — [TV Tropes](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/SongsOfConquest)
- [data] Stack caps are raised by tiered research (for example Arleon Academy's Peasant Mob, Shield to Shield, Tight Formations, each raising max troop size for specific unit types) (search summary) — [soc.th.gl Arleon Academy](https://soc.th.gl/buildings/Arleon/Academy)
- [data] Sources disagree on how caps and slots rise: one says wielder levelling plus academy research paid in ancient amber, another attributes it to an economy research building; probably different game versions (search summary) — [Dot Esports](https://dotesports.com/general/news/songs-of-conquest-how-to-get-more-troops); [TV Tropes](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/SongsOfConquest)
- [dev] Essence is a magic system separate from resources: "Wielders are your leaders and they can draw on the Essence around them to cast mighty spells" (Carl Toftfelt, lead game designer, 24 June 2021) (page read) — [Cubed3 interview](https://www.cubed3.com/features/interviews/songs-of-conquest)
- [dev] "HoMM 2 & 3 are huge inspirations for us when making this game ... but we are doing our own thing with SoC" (Niklas Borglund, lead programmer). The same interview does not discuss resources, economy, stack caps or doomstacks at all (page read) — [Cubed3 interview](https://www.cubed3.com/features/interviews/songs-of-conquest)
- [dev] Magnus Alm (Lavapotion CEO) on why later Heroes games declined: "the newer games have tipped more towards gameplay and mechanics and forgetting about theme and atmosphere" (page read) — [Cubed3 interview](https://www.cubed3.com/features/interviews/songs-of-conquest)
- [press] Named-author analysis (Piotr Kuczynski, Game Anatomy, 20 July 2025): "each unit type has a limit of units in a single stack"; growth stalls at the cap, which pressures the leader to attack; "In the late game, players may spend resources to upgrade the limit a few times"; wielders start with 3 army slots versus up to 7 stacks per hero in HoMM3 (page read) — [Game Anatomy](https://gameanatomy.blog/2025/07/20/how-songs-of-conquest-fixes-issues-known-from-heroes-of-might-and-magic-3/)
- [press] Same article: the wielder limit "increases with each new town and certain town upgrades. It greatly weakens early game exploits" (the HoMM3 exploit being hero chains and suicide-retreat-rehire) (page read) — [Game Anatomy](https://gameanatomy.blog/2025/07/20/how-songs-of-conquest-fixes-issues-known-from-heroes-of-might-and-magic-3/)
- [press] Same article concedes surplus still exists: "Sometimes, the only reason to build some buildings is the excess of resources" (page read) — [Game Anatomy](https://gameanatomy.blog/2025/07/20/how-songs-of-conquest-fixes-issues-known-from-heroes-of-might-and-magic-3/)
- [player] Community unit analysis: early and mid game the bottleneck "isn't troop slots, it's gold"; once slots are full and gold stops constraining, cost efficiency no longer matters and raw unit power does (search summary) — [Steam: Unit Comparison v4](https://steamcommunity.com/app/867210/discussions/0/563659290304345947/)
- [player] An Olden Era forum poster said Songs of Conquest and HoMM3 "had good economy balance in the late game compared to this demo" (search summary) — [Steam: Olden Era gold thread](https://steamcommunity.com/app/3105440/discussions/0/596288556263094384/?ctp=2)

### Inferences
- Songs of Conquest did not simplify the resource list (six versus HoMM3's seven); it simplified the army side. The cap converts "more gold = bigger stack" into "more gold = nothing, unless you buy cap research", so gold has a natural ceiling of usefulness and research is the designated sink.
- For a one-hero-per-side game, a cap on stack size (or on special characters) does the anti-doomstack work that upkeep does elsewhere, without a per-turn charge.

### Gaps
- No Lavapotion statement found on why six resources, or why caps instead of unlimited stacks. The Cubed3 interview does not cover it; Cog Connected, Game Rant and Insider Gaming interviews exist but were not read.
- No press review text (PC Gamer, RPS, Eurogamer) was read on the economy specifically; reception evidence here is one named blog plus Steam posts.
- Exact cap numbers per unit and exact research costs not collected.

## 2. Other HoMM-likes and fantasy 4X: resource count, upkeep, designer reasoning

### Takeaway
The family splits cleanly: HoMM-style games (Olden Era, Songs of Conquest) use six or seven stockpiled resources and no unit upkeep, while fantasy 4X games (Age of Wonders 4, Master of Magic, Eador, SpellForce: Conquest of Eo) use fewer stockpiles plus per-turn unit upkeep in gold, mana or food as the army-size limiter. Designer reasoning was found only for Old World (section 3); for the rest I found rules but not rationale.

### Cited Findings

**Heroes of Might and Magic: Olden Era (Unfrozen / Ubisoft)**
- [data] Seven resources in three classes: common (gold, wood, ore), rare (mercury, gems, crystal) and one special, alchemical dust, new to this game. Sulfur is dropped (search summary of the official site) — [olden-era.com resources](https://www.olden-era.com/en/resources); corroborated by [FinalBoss guide](https://finalboss.io/heroes-of-might-magic-olden-era-complete-resources)
- [data] Conflict: the official wiki's resource description reportedly still lists sulfur; the official site's list omits it. Treat sulfur as uncertain (search summary) — [Hooded Horse wiki: Resources](https://wiki.hoodedhorse.com/Heroes_of_Might_and_Magic_Olden_Era/Resources)
- [data] Alchemical dust cannot be mined. Sources: loose piles, a map object that trades 1 mercury + 1 gem + 1 crystal for 15 dust, weekly storage rewards, disenchanting artifacts (common 10, rare 20, epic 30, legendary 40), guarded objects, hero skills, and two "Alchemists Code" laws giving one-off 75 and 150 dust (search summary of the official page) — [olden-era.com dust](https://olden-era.com/en/resources/dust)
- [player] Demo feedback: "the late game economy is completely unbalanced and provides almost infinite gold", making late play tedious because of recruiting from many castles; one poster argued the late limiter should be creature growth, not gold, and proposed capping town gold income as HoMM3 effectively does with one Capitol (search summary; pre-release build) — [Steam: Why do i have so much gold?](https://steamcommunity.com/app/3105440/discussions/0/596288556263094384/?ctp=2)
- [data] Starting resources were adjusted by difficulty in a beta patch (search summary) — [Patchbot beta patch notes](https://patchbot.io/games/heroes-of-might-and-magic-olden-era/articles/1875-beta-patch-balance-tweaks-spells-heroes-a-new-artifact)

**Age of Wonders 4 (Triumph / Paradox)**
- [data] Local per-city resources: food, production, draft. Global pool: gold, mana, knowledge, imperium, plus casting points, binding essence and several DLC-specific currencies. Wiki page flagged as possibly outdated (verified for v1.012) (page read) — [AoW4 wiki: Resources](https://aow4.paradoxwikis.com/Resources)
- [data] Gold pays upkeep for non-Magic-Origin units and some enchantments, and can "Hurry Production"; mana pays upkeep for Magic Origin units and most unit enchantments; imperium pays upkeep for Tier IV and V units (page read) — [AoW4 wiki: Resources](https://aow4.paradoxwikis.com/Resources)
- [data] Idle queues convert at a loss rather than banking: empty production queue converts at 25% to gold, empty draft queue 25% to food (page read) — [AoW4 wiki: Resources](https://aow4.paradoxwikis.com/Resources)
- [data] Upkeep is a tunable lever used for faction identity and difficulty: High Maintenance realm trait +100%, Feudal Monarch's own army zero upkeep, AI difficulty up to -30%, Martial Ancestry up to -50% (page read) — [AoW4 wiki: Resources](https://aow4.paradoxwikis.com/Resources)
- [data] Fan guide figures: Tier 4 units cost 3 imperium upkeep, Tier 5 cost 7. Version unknown and a March 2023 beta report gave different numbers, so treat as indicative (search summary) — [steamah resource guide](https://steamah.com/age-of-wonders-4-resource-tier-list-guide/)
- [dev] Dev diary 8: gold, mana, knowledge and imperium go to a global pool usable anywhere (search summary) — [Paradox dev diary 8](https://www.paradoxinteractive.com/games/age-of-wonders-4/news/age-of-wonders-4-dev-diary-8)
- [press] Gold income "determines the limits of your army size, and ability to develop your economy" (guide; search summary) — [Fanatical blog](https://www.fanatical.com/en/blog/what-are-the-different-resources-in-age-of-wonders)

**Master of Magic**
- [data] Units need food and often gold upkeep; gold upkeep equals base production cost divided by 50, rounded up; charged automatically each turn; unpaid upkeep destroys units, most recently built first (search summary) — [Master of Magic wiki: Upkeep Cost](https://masterofmagic.fandom.com/wiki/Upkeep_Cost); [Wikipedia](https://en.wikipedia.org/wiki/Master_of_Magic)

**Eador**
- [data] Two currencies (gold and gems) for buildings, units and upkeep; upkeep is per unit per turn in gold and is the bulk of ongoing cost; medals earned in combat raise a unit's upkeep; a Logistics skill reduces army upkeep (search summary of a player guide) — [Steam guide: Introduction to Eador](https://steamcommunity.com/sharedfiles/filedetails/?id=343925502)

**SpellForce: Conquest of Eo**
- [data/player] Upkeep mostly in gold; some units are upkeep-free (militia, zombies, enslaved or "follower" units), and a racial barracks grants free upkeep on three of that race's units; players report gold stays scarce while mana rises as more nodes are unlocked (search summary of Steam threads) — [Steam: ways to deal with units upkeep cost](https://steamcommunity.com/app/1581770/discussions/0/596263931969838262/); [Steam: Gold problems](https://steamcommunity.com/app/1581770/discussions/0/3777994239410558669/)

**King's Bounty**
- [press] Leadership caps how many units of a specific type can be in the army at once, a per-stack cap rather than a whole-army cap (user review; search summary) — [Giant Bomb user review](https://giantbomb.com/user-reviews/id/22593/kings-ransom-perhaps-but-fun)
- [press] King's Bounty II keeps a per-unit cap and has roughly half as many unit types as The Legend (search summary) — [GameBanshee KB2 review](https://www.gamebanshee.com/xxhk8)
- [data, uncertain attribution] A Let's Play mentions "total weekly upkeep is over 110,000 gold". The archive path suggests this is the original 1990 King's Bounty (which charges weekly army pay), not The Legend; not verified (search summary) — [LP Archive](https://lparchive.org/Kings-Bounty/Update%2026/)

**Disciples II**
- [data] Each race's spells rely mainly on its own mana type (for example Empire uses life mana), with other mana types needed for higher-level spells; grove mana only for Elven spells (search summary) — [Wikipedia: Disciples II](https://wikipedia.com/wiki/Disciples_2)

**HoMM reference points surfaced in passing (other researcher covers these in depth)**
- [data] Heroes VI cut the list to four resources: gold, wood, ore/stone, crystals (search summary) — [Gamepressure Heroes VI basics](https://www.gamepressure.com/mightandmagicheroesvi/basics/zb3143)

### Inferences
- Resource count and upkeep trade off across the genre. Games with many stockpiled resource types (HoMM3 7, Olden Era 7, Songs of Conquest 6) charge no upkeep and gate by resource type; games with upkeep tend to gate army size by income and need fewer "key" resources.
- Olden Era's dust is the interesting pattern for a surplus problem: a resource that cannot be mined, is fed by converting other things (rare resources, unwanted artifacts), and so works as a sink for late-game leftovers.
- Age of Wonders 4 splitting upkeep by currency (gold for ordinary units, mana for summoned, imperium for top tiers) shows upkeep being used to gate elite units specifically, which is close to "special characters draw a wage".
- Eador's "medals raise upkeep" and Battle Brothers' level-scaled wage (section 4) are the same idea: veterancy is paid for continuously.

### Gaps
- Hero's Hour: search returned nothing usable on its resource set or designer commentary. Unverified.
- Olden Era: no dev-diary reasoning found for dropping sulfur or adding dust; only the rules.
- King's Bounty: The Legend leadership and gold rules not verified from a primary source; no designer statement found.
- Disciples II / Liberation: could not confirm gold + four mana types tied to territory, absence of unit upkeep, or temple revival costs from a source in this pass.
- Age of Wonders 3: no sourced data collected on its resources or upkeep. Age of Wonders 4 base gold/mana upkeep per tier and hero upkeep not found on the wiki page read.
- No designer rationale found for Master of Magic, Eador or Conquest of Eo upkeep.

## 3. Civilization and other 4X: strategic resources as gates, maintenance, Old World

### Takeaway
Civ IV treated a strategic resource as a binary key (one source, unlimited units); Civ V made it a counted pool where each unit holds one copy, turning the resource into an army-composition cap. Soren Johnson's Old World notes give the clearest designer statement found in this research: maintenance and unit consumption "exist to keep inflation in check" and to stop positive feedback loops snowballing.

### Cited Findings
- [data] Civ IV: one resource tile allowed unlimited units needing it. Civ V: each unit or building requiring a resource uses one copy, and sources yield limited quantities (search summary) — [Civilization wiki: Resource](https://civilization.fandom.com/wiki/Resource); [Giant Bomb Civ V](https://giantbomb.com/wiki/Games/Sid_Meiers_Civilization_V)
- [data] Civ V: a consumed strategic resource is released again when the unit is lost or given away (search summary) — [Civilization wiki: List of resources in Civ5](https://civilization.fandom.com/wiki/List_of_resources_in_Civ5)
- [player] Civ V iron yields vary by map setting; one forum post gives 1 and 3 on sparse and 3 and 9 on abundant (search summary; forum figure) — [CivFanatics: Community Feature: Strategic Resources](https://forums.civfanatics.com/threads/community-feature-strategic-resources.374131/latest)
- [player] Forum view at release: limiting units per resource tile creates wars over resources; others found resources far more common than in Civ IV (search summary) — [Apolyton: strategic resources](https://apolyton.net/forum/civilization-v/civilization-v-general/241192-strategic-resources)
- [dev] Old World has "13 distinct yields ... a lot more than in most 4X games"; the count grew because "we adopted resource stockpiles, which are a transparent way to differentiate unit and improvement production" (Soren Johnson) (page read) — [Old World Designer Notes #5: Yields](https://www.designer-notes.com/?p=1707)
- [dev] "the game needs some way to push back on the player to keep positive feedback loops from snowballing too much" and "Maintenance, unit consumption, and law upkeep all exist to keep inflation in check" (Soren Johnson) (page read) — [Old World Designer Notes #5: Yields](https://www.designer-notes.com/?p=1707)
- [dev] On surplus: "Unused Growth went into making more citizens, so it felt strange that unused Civics and Training would just disappear", hence stockpiles; a market "gives players the flexibility to buy and sell their stockpiles as needed" but was tuned as "an option only when necessary, so we discouraged its overuse" (page read) — [Old World Designer Notes #5: Yields](https://www.designer-notes.com/?p=1707)
- [dev] Orders as a resource: "each unit can be moved as many times as desired, until the player runs out of Orders" (search summary) — [Old World Designer Notes #1: Orders](https://www.designer-notes.com/old-world-designer-notes-1-orders/)
- [dev] Orders, limited city sites and one unit per tile are meant to be read "as part of a single holistic system" (search summary) — [Old World Designer Notes #3: One Unit per Tile](https://www.designer-notes.com/?p=1696)
- [press] Ed Beach said Jon Shafer's self-criticism of Civ V (one unit per tile, AI) was "a little harsh" (search summary; not about resources) — [PC Gamer](https://www.pcgamer.com/civilization-v-designer-ed-beach-jon-shafer/)

### Inferences
- Counted strategic resources are a soft unit cap by type: the Civ V model is equivalent to "each mine supports N elite units". For a 5-tier roster this is an alternative to gold upkeep for limiting top-tier stacks.
- Johnson frames upkeep as an inflation control rather than a punishment, and pairs a conversion market with deliberate friction so surplus has an outlet without making resource types interchangeable.
- Old World's Orders show that the scarce resource need not be material at all: actions per turn can be the limiter when gold is abundant.

### Gaps
- No Jon Shafer statement found on why Civ V moved to counted strategic resources.
- Civ IV/V/VI unit maintenance formulas not found in sources (Civ VI's per-turn strategic resource upkeep also not sourced here).
- The Designer Notes podcast was not searched for episode-level commentary.

## 4. Upkeep and wages for heroes and units

### Takeaway
Battle Brothers is the closest precedent for a level-scaled daily wage: since the 2018 Beasts & Exploration update, wage rises by 10% of base wage per level to level 11 and 5% per level after, explicitly so that early pressure is low and veteran elites are expensive. The recurring criticism of upkeep is that it reads as punishment for winning, and that per-army multipliers push players toward a single doomstack.

### Cited Findings
- [dev] Battle Brothers, Dev Blog #110 (3 November 2018): "previously you paid 2 additional crowns per character level"; "you'll now pay a cumulative 10% of a character's base wage for every level after the first and until the 11th, and then 5% of a character's base wage for every level afterwards" (page read, GameBanshee reproduction of the Overhype blog) — [GameBanshee: Dev Blog #110](http://www.gamebanshee.com/k4hqy)
- [dev] Stated reasons: "there's less wage pressure in the beginning, which gives you more leeway to actually explore the world earlier"; low-tier backgrounds become cheap to keep and high-tier veterans much dearer, giving "a reason to diversify your company composition in long campaigns" (page read) — [GameBanshee: Dev Blog #110](http://www.gamebanshee.com/k4hqy)
- [dev] Base wages were re-set "to be more in line with their actual worth as defined by how often they're picked by players", and "there's a small random factor on the daily wage demands of all characters" (page read) — [GameBanshee: Dev Blog #110](http://www.gamebanshee.com/k4hqy)
- [player] Players confirm wages "rise by 10% per level until 11 and then a lot slower", and that a pricier recruit of the same background and level has the Greedy trait (search summary) — [Steam: Battle Brothers discussion](https://steamcommunity.com/app/365360/discussions/0/1743353798895588431)
- [dev] Battle Brothers, Dev Blog #79 on injuries: "Permadeath is and will remain an important part of Battle Brothers, though not every downed character has to be quite dead. From a design perspective it is a tool to cushion the impact that losing important characters can have on your campaign." Permanent injuries are all negative but some carry a positive side; temples treat wounds faster and without field risks (search summary) — [IndieDB: Dev Blog #79](https://www.indiedb.com/news/dev-blog-79-progress-update-injury-mechanics)
- [dev] Old World: maintenance and unit consumption "exist to keep inflation in check" (page read) — [Old World Designer Notes #5](https://www.designer-notes.com/?p=1707)
- [data] Age of Wonders 4 charges ongoing gold, mana or imperium for every unit, by unit origin and tier (page read) — [AoW4 wiki: Resources](https://aow4.paradoxwikis.com/Resources)
- [data] Master of Magic upkeep = production cost / 50 rounded up, with disbanding when unpaid (search summary) — [Master of Magic wiki](https://masterofmagic.fandom.com/wiki/Upkeep_Cost)
- [data] Darkest Dungeon has no wage; the recurring cost is paying gold for stress relief and quirk treatment between expeditions, death is permanent, and replacements arrive free at comparable power (search summary) — [Darkest Dungeon wiki: Stress](https://darkestdungeon.gamepedia.com/Stress_Bar); [Wikipedia](https://wikipedia.com/wiki/Darkest_Dungeon)
- [press] Named-author essay (Callum "GGTheMachine" McCole, Wayward Strategy, 6 July 2020): "Upkeep passively helps the players with smaller armies catch up"; in Company of Heroes players "are not thinking about upkeep drain", whereas Warcraft III "upkeep hits sudden, sharp thresholds" and "I hate this system because it feels punishing" (page read) — [Wayward Strategy: Anti-snowball design](https://waywardstrategy.com/2020/07/06/anti-snowball-design/)
- [press] Same essay's rule: "Anti-snowball features should be subtle so that the winning player does not feel they are being punished"; engineered mechanisms like upkeep are justified when the game has strong pro-snowball mechanics such as veterancy (page read) — [Wayward Strategy](https://waywardstrategy.com/2020/07/06/anti-snowball-design/)
- [player] Total War: Warhammer II: the per-army upkeep multiplier is called "a terrible mechanic who encourages the player to build doom stacks"; suggested alternative is higher baseline unit upkeep with no per-army multiplier (search summary) — [Steam: TW Warhammer II thread](https://steamcommunity.com/app/594570/discussions/0/1629663905407761006)
- [player] Total War: Warhammer III: anti-snowball upkeep felt forced, like bureaucracy eating a growing share of income; a larger state should field larger armies (search summary) — [Steam: TW Warhammer III thread](https://steamcommunity.com/app/1142710/discussions/0/6273017912359524323)

### Inferences
- A wage as a percentage of base wage per level (Battle Brothers) scales smoothly and stays proportionate to the character's tier, which fits the project's "bonuses start small and grow with levels" rule better than flat increments. The Battle Brothers designers moved away from a flat per-level increment for exactly that reason.
- The designs that draw least complaint charge upkeep smoothly per unit (Company of Heroes, Master of Magic, Age of Wonders); those that draw most complaint use thresholds or per-army multipliers (Warcraft III, Total War supply lines).
- Veterancy plus revival is a pro-snowball combination; by McCole's test that is the case where an explicit wage is warranted. Battle Brothers' injuries show a middle path between free revival and permadeath: the character survives but carries a lasting cost.

### Gaps
- XCOM monthly facility and soldier costs, Total War upkeep numbers and Creative Assembly's own rationale for supply lines, and Fire Emblem (no upkeep) were not sourced in this pass.
- Battle Brothers base wage values per background and temple treatment prices not found. The Dev Blog #110 figures are from 2018 and later patches may differ.
- No source found that measures upkeep's effect on late-game surplus quantitatively; all evidence is designer intent or player opinion.

## 5. Hero death and revival costs

### Takeaway
HoMM3 makes hero loss cheap by design: a hero who retreats keeps artifacts, loses the army and can be re-hired at the tavern for the flat 2,500 gold hire price, which players exploit. Songs of Conquest instead uses a decaying revival fee (expensive at once, free after five rounds), and Age of Wonders 4 charges mana at a building (the crypt).

### Cited Findings
- [data] HoMM3 tavern: heroes cost 2,500 gold; two are always on offer; a replacement appears immediately after hiring; the two offered at the start of a week come with their regular starting army, later replacements with a single first-level creature (page read) — [heroes.thelazy.net: Tavern](https://heroes.thelazy.net/index.php/Tavern)
- [data] HoMM3 retreat: the hero keeps all artifacts, loses the whole army, earns no experience from that battle, and reappears in the tavern with one unit of their default stack (page read) — [heroes.thelazy.net: Flee](https://heroes.thelazy.net/index.php/Flee)
- [data] HoMM3 surrender (hero versus hero only): pay the enemy gold equal to half the recruitment cost of the remaining creatures; the hero keeps surviving troops and artifacts and returns to the tavern; the enemy may refuse, except in Horn of the Abyss where refusal is not possible; Diplomacy and several artifacts reduce the cost (page read) — [heroes.thelazy.net: Flee](https://heroes.thelazy.net/index.php/Flee)
- [data] HoMM3: no fleeing with Shackles of War in play, when defending a siege (Stronghold Escape Tunnel excepted), or without enough gold to surrender; in HotA the attacker cannot retreat or surrender in the first round after casting a spell (page read) — [heroes.thelazy.net: Flee](https://heroes.thelazy.net/index.php/Flee)
- [press] The retreat rule is a known exploit: players "send their main hero on a suicide mission, so they can retreat, and rehire the hero in the town's tavern for a price of 2500 gold" (Piotr Kuczynski) (page read) — [Game Anatomy](https://gameanatomy.blog/2025/07/20/how-songs-of-conquest-fixes-issues-known-from-heroes-of-might-and-magic-3/)
- [data] Songs of Conquest: a defeated wielder can be revived at any owned town or settlement from the next round for a cost; after five rounds revival is free (tips site; search summary) — [Magic Game World](https://www.magicgameworld.com/?p=63144)
- [data] Songs of Conquest: early revival is "initially very expensive"; one screenshot example cost 4,000 gold plus other resources. Scaling rule not stated (search summary) — [Gamepressure: How to resurrect a Wielder](https://www.gamepressure.com/songs-of-conquest/how-to-resurrect-a-wielder/zb1142c)
- [data] Age of Wonders 4: dead heroes go to a crypt, unlocked through the Wizard Tower; friendly heroes can be resurrected from the crypt tab; enemy remains are visible but cannot be raised (search summary) — [GameWatcher guide](https://www.gamewatcher.com/age-of-wonders-4/guides/how-to-resurrect-heroes-in-age-of-wonders-4)
- [data] Age of Wonders 4: killing a hero pays the killer War Spoils of 5 per hero level (Empires & Ashes), so hero level sets the bounty (page read) — [AoW4 wiki: Resources](https://aow4.paradoxwikis.com/Resources)
- [data] Heroes IV (per a Gamepressure guide page): hero hire cost depends on hero level and the number of heroes already owned (search summary) — [Gamepressure: Recruitation, retreat, death](https://www.gamepressure.com/mightandmagicheroesvi/recrutation-retreat-death/za314b)
- [data] Battle Brothers: no resurrection; permanent injuries are the cushion against losing key characters (search summary) — [IndieDB: Dev Blog #79](https://www.indiedb.com/news/dev-blog-79-progress-update-injury-mechanics)

### Inferences
- Three distinct revival pricing models are in use: flat fee (HoMM3 2,500), fee that decays with waiting time (Songs of Conquest), and fee in a second currency at a building (Age of Wonders 4 mana at the crypt). A level-based fee as the project plans resembles Heroes IV's level-dependent hire cost and the Age of Wonders 4 per-level bounty.
- The Songs of Conquest decay model gives the loser a choice between paying now and losing tempo, which is a catch-up-friendly design: a player who is broke still gets the character back.
- HoMM3's flat fee with kept artifacts shows the risk of cheap revival: death becomes a teleport and a tactic. A fee that scales with level, plus a wage, removes that.

### Gaps
- HoMM3: neither wiki page read states explicitly that a re-hired hero keeps level, skills and experience (this is standard game knowledge but unsourced here), nor what happens to a hero defeated without retreating.
- Age of Wonders 4 resurrection price: only anecdotes surfaced (a Steam reply mentioning 300 mana, and a community mod using 50 mana + 25 per hero level); no official figure and I could not pin the anecdote to a specific thread.
- Songs of Conquest revival cost formula and whether it scales with wielder level not found on an official source.
- Heroes V, VI, VII revival rules not researched here (assigned elsewhere). Age of Wonders 3 hero resurrection: only a thread about researching a Resurrect Hero spell surfaced, no rules.

## 6. Late-game surplus: how games deal with "gold stops mattering"

### Takeaway
Surplus is a recognised, mostly unsolved feature of HoMM-likes: Olden Era's demo drew "almost infinite gold" complaints, and even a favourable Songs of Conquest analysis admits buildings get bought only because resources are spare. The working remedies found are a hard cap that shifts the constraint off gold (stack caps), designated sinks (cap research, dust conversion), continuous drains (upkeep) and lossy conversion (Age of Wonders 4's 25% idle conversion, Old World's deliberately poor market).

### Cited Findings
- [player] Olden Era demo: late-game economy "provides almost infinite gold"; suggested fixes are making creature growth rather than gold the late limiter and limiting town gold income (search summary) — [Steam: Why do i have so much gold?](https://steamcommunity.com/app/3105440/discussions/0/596288556263094384/?ctp=2)
- [press] Songs of Conquest: "At some point, you'll reach the limit and won't be able to increase your army's strength anymore"; "In the late game, players may spend resources to upgrade the limit a few times"; "Sometimes, the only reason to build some buildings is the excess of resources" (page read) — [Game Anatomy](https://gameanatomy.blog/2025/07/20/how-songs-of-conquest-fixes-issues-known-from-heroes-of-might-and-magic-3/)
- [press] Same article on stalemate: "Technically, both players will progress each week, but their relative strength will remain the same"; and on snowballing: "The bigger the advantage you have over enemies, the smaller your losses will be during the combat" (page read) — [Game Anatomy](https://gameanatomy.blog/2025/07/20/how-songs-of-conquest-fixes-issues-known-from-heroes-of-might-and-magic-3/)
- [player] Songs of Conquest phases: gold is the bottleneck early and mid game; once slots are full, gold stops being the constraint and only raw unit power matters (search summary) — [Steam: Unit Comparison v4](https://steamcommunity.com/app/867210/discussions/0/563659290304345947/)
- [data] Olden Era converts leftovers into a special resource: 1 mercury + 1 gem + 1 crystal for 15 dust, and artifacts disenchant for 10 to 40 dust (search summary) — [olden-era.com dust](https://olden-era.com/en/resources/dust)
- [data] Age of Wonders 4: gold can hurry production (rush-buy), and idle production converts to gold at only 25% (page read) — [AoW4 wiki: Resources](https://aow4.paradoxwikis.com/Resources)
- [dev] Old World: stockpiles exist so surplus does not vanish, but the market is made unattractive on purpose, "an option only when necessary" (page read) — [Old World Designer Notes #5](https://www.designer-notes.com/?p=1707)
- [player] Conquest of Eo shows the opposite outcome under upkeep: gold stays rare through the game while mana grows (search summary) — [Steam: Gold problems](https://steamcommunity.com/app/1581770/discussions/0/3777994239410558669/)

### Inferences
- In a no-upkeep HoMM-like, income grows roughly linearly with towns and mines while the things to buy are bounded per week (creature growth) or one-off (buildings). Surplus is structural once the build tree is done, unless something scales with income.
- The sinks seen in practice, ranked by how directly they touch the project's situation: a daily wage and level-based revival fee for special characters (Battle Brothers model), research that raises a cap (Songs of Conquest), conversion of surplus into a scarce special resource (Olden Era dust), and rush-buy at a premium (Age of Wonders).
- A lossy outlet is the common thread in Age of Wonders 4 and Old World: surplus can always be spent, but at a bad rate, so it never becomes worthless and never becomes a substitute for the scarce resource.

### Gaps
- No designer statement found from a HoMM-like studio that names late-game gold surplus as a problem and explains a fix; the evidence is one named blog and forum posts.
- HoMM3's own sinks (Capitol income against weekly creature cost, artifact merchants, trading posts) and HoMM5+ caravans and town conversion were left to the other researcher and not sourced here.
- Age of Wonders rush-buy price formula not found.

## 7. Competitive HoMM3 (HotA) practice: how players constrain the economy

### Takeaway
Competitive HotA play does not restrict resources or the marketplace; it constrains time (chess-clock turn timers), variance (restarts, town rerolls and bans) and mobility spells, and it uses starting gold as the balancing currency: players bid gold for colour and town, paid from the winner's starting gold to the opponent. There is no game-length limit on Jebus Cross.

### Cited Findings
- [data] Jebus Cross: turn limit 10 minutes with a chess timer (16:00+08:00+02:00); simultaneous turns run through day 116 (month 1, week 1, day 6); "There is no limit on the game length" outside specific tournaments or mutual agreement (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] Other templates use shorter clocks, for example Kerberos "8 minutes, with chess timer (21:00+08:00+01:15)" (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] Gold as handicap: bids "must be greater than previous", in multiples of 100, capped at the bidder's starting gold; the winning bid moves from the winner's starting gold to the other player. Barter "Does not fit games with 200% difficulty" (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] "Each player may pay the opponent 500 gold in order to reroll the castle pair"; by agreement each player may ban one castle for 500 gold (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] Restarts: "Every player has a right to declare a restart without explanation before the end of his/her turn"; 2 first-day restarts (111+111) or one second-day restart (112); many templates allow only one, on day one (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] Mobility limits: Dimension Door on S to XL-U and H-U templates "may be used by each hero no more than once a day"; Jebus Cross requires defeating the specific guard before entering the central treasure zone (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] Some templates ban or restrict Necropolis as a starting town (Apocalypse: "The starting town cannot be Necropolis"); all buildings, creature upgrades and spell scrolls are otherwise allowed (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] "In case of a stalemate in combat, the attacker must retreat or surrender" (page read) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] The rules page contains no restrictions on trading, the marketplace or resource types (page read; absence noted) — [h3hota.com online rules](https://h3hota.com/en/rules)
- [data] Jebus Cross template: map size XL-U or L-U; zones cannot hold more mines than the layout prescribes; all town and guard alignments allowed (search summary) — [Heroes 3 wiki: Jebus Cross](https://heroes.shoutwiki.com/wiki/Jebus_Cross)
- [data] HotA removes the option to refuse a surrender (page read) — [heroes.thelazy.net: Flee](https://heroes.thelazy.net/index.php/Flee)

### Inferences
- Competitive players leave the seven-resource economy intact and control it at the template level (mine counts per zone, rich central treasure zone) rather than by rule. The economy is shaped by the map, not by house rules.
- Games on Jebus Cross are typically decided before late-game surplus appears, so the competitive answer to "gold stops mattering" is pace: a rich map and a decisive main-army fight, with a clock. That is a map-design remedy available to a skirmish game.
- Using starting gold as the bidding currency shows that early gold is treated as the unit of advantage: a few hundred gold on day one is considered meaningful compensation.

### Gaps
- Typical Jebus Cross game length in days and the "red rush" norm were not found in a source. The claim that games end before surplus appears is my inference, not a cited fact.
- No source read on how templates set mine and treasure values numerically.
- Tournament-specific rule sets (victory-by-date) were mentioned but not detailed on the page.
