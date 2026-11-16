# RTS resource economies as design references for resource count

Evidence labels used throughout:
- **[DATA]** exact game data (official page or wiki)
- **[DESIGNER]** statement by a named developer, or official developer text
- **[ANALYSIS]** published analysis by a named author
- **[PLAYER]** anonymous or community opinion
- **[SECONDHAND]** reached me only as a search-engine summary or a third party's paraphrase; the page itself was not read (several tl.net, Liquipedia and Hive Workshop pages returned HTTP 403)

Research caveat: page contents were read through an automated summariser. Quotes marked as verbatim were returned as verbatim by that tool, but none were checked against the page by eye. Treat wording as close, not certified.

## StarCraft and StarCraft II: minerals, vespene gas and supply. Why two, what gas does, and what Blizzard said about changing the economy

### Takeaway
I found no primary designer statement explaining why StarCraft has exactly two resources or why a third was never added; the "gas gates tech" explanation is well supported by game rules and analysis but not by a findable Blizzard quote. What is well documented is that Blizzard's Legacy of the Void change (David Kim, 2014 to 2015) altered how fast bases run out rather than the number or kind of resources, with the stated aim of forcing players out onto the map.

### Cited Findings
- [DATA] StarCraft II's official guide describes two resources per race, minerals and vespene gas; every unit built from a building needs minerals, while basic units and structures need no gas. A refinery-type building must be placed on a geyser before gas can be harvested. — [Blizzard News, Game Guide: Resources](https://news.blizzard.com/en-us/article/4488900/game-guide-resources); [StarCraft Wiki, Vespene gas](https://starcraft.fandom.com/wiki/Vespene_gas) (both read as search summaries)
- [DATA] Geysers were reduced from 5000 to 2500 gas during StarCraft II development because bases now had two of them. — [StarCraft Wiki, Vespene gas](https://starcraft.fandom.com/wiki/Vespene_gas) [SECONDHAND]
- [DESIGNER] David Kim, 17 December 2014: the BlizzCon build of Legacy of the Void cut resources to 70% of Heart of the Swarm levels; "From our playtesting, we really liked that this set-up encouraged players to move out more and take expansions more aggressively." The concern was "the potential diminished importance of harassment since workers were being transferred much earlier." — [Blizzard News, LotV Multiplayer Development Update, 17 Dec 2014](https://news.blizzard.com/en-us/starcraft2/17222794/legacy-of-the-void-multiplayer-development-update-december-17-2014)
- [DESIGNER] Same update: the replacement model was "Half of the mineral patches have 1500 (same as HotS), and the other half has 750," with gas at 75% of the total. The reasoning given was that a base still works at reduced efficiency after the small patches run out, so the push to expand remains but harassment still matters. The team said it had only tested this for a few weeks. — [Blizzard News, 17 Dec 2014](https://news.blizzard.com/en-us/starcraft2/17222794/legacy-of-the-void-multiplayer-development-update-december-17-2014)
- [DESIGNER] Same update, on starting workers: "we feel 12 is the correct number because that number feels like the point right before decisions start diverging." — [Blizzard News, 17 Dec 2014](https://news.blizzard.com/en-us/starcraft2/17222794/legacy-of-the-void-multiplayer-development-update-december-17-2014)
- [DESIGNER] Same update: the resource change hit Protoss hardest when taking extra bases, so a planned Photon Overcharge nerf was dropped. That is, an economy change forced a compensating unit-balance change. — [Blizzard News, 17 Dec 2014](https://news.blizzard.com/en-us/starcraft2/17222794/legacy-of-the-void-multiplayer-development-update-december-17-2014)
- [DESIGNER] The beta shipped with the 1500/750 split; on 28 April 2015 Blizzard raised the small patches to 60% because the pressure to expand "might be too great in its current state". — [LotV Beta Patch 1.0 Notes](https://news.blizzard.com/en-gb/article/18483059/starcraft-ii-legacy-of-the-void-beta-patch-1-0-notes); [Beta Balance Update Preview, April 28](https://news.blizzard.com/en-gb/article/18792769/legacy-of-the-void-beta-balance-update-preview-april-28) [SECONDHAND]
- Conflict: the StarCraft fan wiki lists the smaller patches as 900, Blizzard's beta notes say 750. The 900 figure is 60% of 1500 and so matches the April 2015 adjustment; the two sources probably describe different dates. — [StarCraft Wiki, LotV beta](https://starcraft.fandom.com/wiki/StarCraft_II:_Legacy_of_the_Void_beta) vs [Blizzard beta notes](https://news.blizzard.com/en-gb/article/18483059/starcraft-ii-legacy-of-the-void-beta-patch-1-0-notes)
- [ANALYSIS, community] "A Treatise on the Economy of SCII" (Team Liquid strategy team, author ZeromuS, 2015) argued that Blizzard's model kept the same largely linear income curve and merely made bases mine out faster, and proposed "breaking the worker pair". Double harvest: a worker makes two harvest passes and returns 10 minerals instead of 5. A playable extension mod "Double Harvesting (TeamLiquid)" was released for HotS custom games. — [TL: A Treatise on the Economy of SCII](https://tl.net/forum/legacy-of-the-void/482775-a-treatise-on-the-economy-of-scii); [TL: How to Play the Double Harvest Extension Mod](https://tl.net/forum/legacy-of-the-void/483642-how-to-play-the-double-harvest-extension-mod) [SECONDHAND, both 403 on direct read]
- [PLAYER] In the TL thread "David Kim's thoughts on resourcing in Void", posters claimed Kim did not understand the double harvest model and did not regard three-base saturation as a real problem. These are partisan fan readings of his remarks, not his words. — [TL thread 483586](https://tl.net/forum/legacy-of-the-void/483586-david-kims-thoughts-on-resourcing-in-void) [SECONDHAND]
- [DESIGNER] Dustin Browder (Heart of the Swarm interview): "Terrans have to pay for that board control with gas. The Zerg get board control for minerals." This shows the designers treating which resource a capability costs as a per-race balance lever. — [PC Gamer, HotS mega interview with Dustin Browder](https://www.pcgamer.com/starcraft-ii-heart-of-the-swarm-mega-interview-with-dustin-browder/) [SECONDHAND]
- [DESIGNER] Browder (TL interview, Wings of Liberty era): an earlier geyser design shut down briefly after a set amount of gas so that players had to tend their income; it proved very hard to balance and risked being annoying, and the team wanted to "reward players rather than annoy them". — [TL: Dustin Browder Interview](https://tl.net/forum/starcraft-2/92932-dustin-browder-interview) [SECONDHAND, paraphrase]
- [ANALYSIS] Brandon Casteel: in StarCraft "about half of your army by population usually ends up being composed of a single unit: workers." — [Wayward Strategy, How do we improve resource harvesting in RTS games? (2019)](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)
- [ANALYSIS] Casteel on the general pattern StarCraft exemplifies: "Typically, income flow with the 'scarce' resource ends up determining the player's overall access to high tech units." — [Wayward Strategy, Thought experiment: scarce-resource RTS (2015)](https://waywardstrategy.com/2015/02/23/thought-experiment-scarce-resource-rts/)

### Inferences
- Minerals and gas are one "plentiful" and one "scarce" resource. The mineral/gas split gives every unit a two-number price, which is enough to express "cheap and many" against "few and advanced" without a third currency. Supply is a cap, not a currency: it is paid for in minerals.
- When Blizzard wanted different economic behaviour it changed amounts and depletion speed, never the resource count. Across three SC2 releases the count stayed at two. The community counter-proposal (double harvest) also kept two resources and changed only the income curve per worker. Both sides treated resource count as fixed and tuning as the lever.
- The Protoss/Photon Overcharge knock-on is a caution: economy changes ripple into faction balance immediately.

### Gaps
- No primary source found for why StarCraft dropped from Warcraft II's three resources (gold, lumber, oil) to two, or for any Blizzard statement rejecting a third resource. The usual explanations are fan reasoning. Bill Roper and Rob Pardo statements on this: none found.
- No direct quote found from Browder or Kim on high-yield (gold) minerals or on why SC2 kept two resources.
- David Kim's own text replying to the double harvest proposal was not retrieved (tl.net blocked direct reads); only fan characterisations of it.
- Exact figures often repeated but not verified here: minerals per trip (commonly given as 8 in Brood War, 5 in SC2), the 200 supply cap, 16 workers on minerals as optimal per SC2 base, and "three-base cap". Liquipedia would confirm them but was not readable.
- The claim that gas timing is a primary scouting signal (seeing an opponent's gas count reveals their tech plan) is standard in commentary by Day[9], Artosis and others; I found no citable source in this pass.

## Warcraft III: gold, lumber, food and the upkeep tax; hero revival cost and time

### Takeaway
Upkeep has two documented purposes that sit side by side: Blizzard's official text says it fosters aggression and keeps armies small so heroes matter, while lead artist Rob McNaughton said in 2020 that it began as a response to weak 3D hardware. Hero revival is a clean, level-scaled formula: 40% of the hero's price at level 1, plus 10% per level, with caps on both gold and time.

### Cited Findings
- [DATA] Upkeep in The Frozen Throne: 0 to 50 food = no upkeep, keep 100% of gold; 51 to 80 = low upkeep, keep 70%; 81 to 100 = high upkeep, keep 40%. It is described only as "a tax on your Gold mining"; lumber is not mentioned as affected. — [Battle.net classic, Basics: Upkeep](http://classic.battle.net/war3/basics/upkeep.shtml)
- Correction to the brief: the thresholds are 50 and 80 food, and the incomes are 100/70/40%, not reductions at "50/80" to other values. In Reign of Chaos each threshold was 10 lower (0 to 40, 41 to 70, 71 to 90). — [Warcraft Wiki, Upkeep](https://warcraft.wiki.gg/wiki/Upkeep)
- [DESIGNER, official text] "Upkeep has been included to improve tactical management for players while fostering a more aggressive style of gameplay." Upkeep is also there to focus the game on smaller numbers of units so heroes stay relevant, and High Upkeep is "MEANT to be very punishing". Official advice: stay in Low Upkeep in normal play, enter High Upkeep just before a major attack, and avoid it unless you hold two or three expansions. — [Battle.net classic, Basics: Upkeep](http://classic.battle.net/war3/basics/upkeep.shtml); [Warcraft Wiki, Upkeep](https://warcraft.wiki.gg/wiki/Upkeep)
- [DESIGNER] Rob McNaughton, lead artist (2020): "Coming out of StarCraft you're able to have unit caps that are pretty high... But Warcraft 3 was a fledgling RTS in 3D, and we didn't have unlimited memory back in those days. 3D hardware was pretty weak. So there was a mechanic that we built into the game: upkeep." And: "Of course we kept it because it's integral to the game now, but if I could do anything differently, I would rather have more units." — [PCGamesN, Dustin Bailey, 29 Jan 2020](https://pcgamesn.com/warcraft-3/upkeep)
- [DESIGNER] McNaughton, same press round: "Upkeep is a mechanic that keeps your unit count down"; "it became one of the iconic things in Warcraft III and made us focus on the heroes". — [Game Informer, 28 Jan 2020](https://gameinformer.com/interview/2020/01/28/what-makes-warcraft-iii-reforged-different-from-the-original)
- [DESIGNER, weak] Chris Sigaty is reported as defending upkeep as "a really good dilemma to put you in as a player". This came from a search summary and I could not tie it to a page I read. — attributed to [PCGamesN](https://pcgamesn.com/warcraft-3/upkeep) [SECONDHAND]
- [PLAYER] Reforged-era official forum threads asked for upkeep to be changed or removed ("WC3 economy rework"), so reception is split to this day. — [Blizzard forums: Will unit upkeep still be a thing?](https://us.forums.blizzard.com/en/warcraft3/t/will-unit-upkeep-still-be-a-thing/1024); [WC3 economy rework](https://us.forums.blizzard.com/en/warcraft3/t/wc3-economy-rework-upkeep-mechanics-change-or-removal/29933) [SECONDHAND, threads not read]
- [PLAYER] A commenter on Wayward Strategy: WC3 "did some interesting experimenting with upkeep", and lumber was the better resource because it "left an impact on the map" whereas gold was "little more than a little line of trundling workers." — [Wayward Strategy comments, 2019](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)
- [DATA] Heroes: up to three per player in melee. The first hero costs only food; later ones also cost gold and lumber. A dead hero is revived at an Altar, or instantly at a Tavern at a higher price (Frozen Throne). Revived heroes keep level, spells and items. — [Warcraft Wiki, Hero](https://warcraft.wiki.gg/wiki/Hero_unit); [Battle.net classic, Heroes FAQ](https://classic.battle.net/war3/faq/heroes.shtml)
- [DESIGNER, official text] "Revival cost is based upon how much it costs to build the Hero" and "is further modified by the current level"; "reviving a Level 2 Paladin would cost less than training a new Level 1 Paladin." — [Battle.net classic, Heroes FAQ](https://classic.battle.net/war3/faq/heroes.shtml)
- [DATA] Altar revival caps: maximum 550 gold and 0 lumber; revive time capped at 110 seconds. — [Battle.net classic, Hero Basics](http://classic.battle.net/war3/basics/heroes.shtml) [SECONDHAND]
- [DATA] Revival table endpoints: level 1 = 170 gold, 36 s; level 10 = 550 gold, 110 s. — [Liquipedia, Altar](https://liquipedia.net/warcraft/Altar) [SECONDHAND]
- [DATA, community-sourced] Formula from the game's gameplay constants as quoted on modding forums: gold cost = hero price × (ReviveBaseFactor 0.40 + ReviveLevelFactor 0.10 × (level − 1)), capped at price × ReviveMaxFactor. Time = hero build time × level × ReviveTimeFactor 0.65, capped at build time × ReviveMaxTimeFactor 2.0. — [Hive Workshop, Gameplay Constants "Hero Revive Cost"](https://www.hiveworkshop.com/threads/gameplay-constants-hero-revive-cost.354891/); [Hive Workshop, Hero Revival Time](https://www.hiveworkshop.com/threads/hero-revival-time.209984/); [wcreplays, Hero Respawn times](https://www.wcreplays.com/forums/showthread.php?t=122082) [SECONDHAND; forum users disagreed on one worked example]
- [DATA] Tavern instant revive: 80% of the hero's gold and lumber cost at level 1, plus 20% per level, to a maximum of 1400 gold and 350 lumber; the hero returns with 50% health and 0 mana. — [Wowpedia, Tavern (Warcraft III)](https://wowpedia.fandom.com/wiki/Tavern_(Warcraft_III)) [SECONDHAND]
- [DATA] Related hero rules: level cap 10; killing an enemy hero gives 100 XP at level 1 rising to 300 at level 5 and above; a player with only one hero gets 15% or 30% bonus XP at tier 2 or 3 town hall. — [Warcraft Wiki, Hero](https://warcraft.wiki.gg/wiki/Hero_unit)

### Inferences
- The forum formula checks out against the official table (my arithmetic, assuming the standard 425 gold hero price and 55 s build time, which the Hive thread uses): 425 × 0.40 = 170 at level 1; 425 × (0.40 + 0.90) = 552.5 at level 10, matching the 550 cap; 55 × 1 × 0.65 = 35.75 s, matching 36 s; 55 × 2.0 = 110 s cap, reached at level 4 (55 × 4 × 0.65 = 143 > 110). So time stops scaling early while gold keeps scaling to level 10. I am fairly confident in the formula for that reason, though the constants themselves come from forum posts.
- Design shape worth copying: revival is always cheaper than the hero's first purchase at low level, never exceeds about 1.3 times the purchase price, costs no lumber, and has a paid shortcut (tavern, roughly double) that returns a weakened hero. Death costs time and gold, not the character.
- Upkeep is a tax on income, not a per-unit wage. It is a step function with two thresholds, which makes it easy to read and creates a clear decision ("sit at 50 or push to 80"). A daily wage for hired characters is the same family of mechanic but linear per head.
- Upkeep makes a large standing army expensive to hold, so the correct play is to cross the threshold just before attacking. Blizzard's own advice says so. It therefore encourages aggression at the moment of commitment and thrift otherwise.
- The origin story matters for a small game: a constraint adopted for technical reasons became the identity of the design because it pushed attention onto a few heroes.

### Gaps
- No first-hand Rob Pardo statement on upkeep was found. One low-quality profile page attributes the idea to him; treat "Pardo designed upkeep to stop zerging" as unsourced. No Bill Roper statement found.
- No 2002-era developer interview found; all named developer quotes are from 2020 retrospectives.
- The gameplay constants were not read from the game data or from Liquipedia directly (both blocked). The Liquipedia table for levels 2 to 9 was not retrieved.
- Whether upkeep affects lumber income is not stated on the official page; it is widely said to be gold only.
- No data found on how players received upkeep at launch in 2002, only present-day forum threads.

## Age of Empires II: four resources, the gold-runs-out design and the market

### Takeaway
The four-resource roles are clear from the game and from analysis (food and wood plentiful, gold scarce and gating strong units, stone for defences), but I found no designer statement that the "trash unit" late game was intended. The one Ensemble postmortem I read says nothing about resource design.

### Cited Findings
- [DATA] Four resources: food, wood, gold, stone. Gold comes from gold mines, trade, or relics held in a monastery. — [Wikipedia, Age of Empires II](https://en.wikipedia.org/wiki/Age_of_Empires_II) [SECONDHAND]
- [DATA, official] The supply of gold falls over a game because there is a limited number of gold mines. — [ageofempires.com, Learn to Play: Military Units](https://ageofempires.com/learn-to-play/military-and-economy-aoe2) [SECONDHAND]
- [ANALYSIS] Casteel: "wood is spent mostly on production and economy, and stone mostly on defenses." — [Wayward Strategy, Food, Gold, and Beyond (2021/2022)](https://waywardstrategy.com/2022/01/23/food-gold-and-beyond/) [SECONDHAND]
- [ANALYSIS] Casteel calls Age of Empires food a "gold standard" of resource design because it has many sources (hunt, berries, farms, fish) that create early choices and openings for harassment. — [Wayward Strategy, 2019](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)
- [DESIGNER] Matthew Pritchard's postmortem (7 March 2000) does not discuss gold, stone, the market or counters. It records that the sequel wish list included "off-map trade, renewable resources, combat facings, sophisticated diplomacy and systems of religion", that "we had bitten off more than we could chew and the game's design was losing focus", and that the team chose to "reset the units to an AoE baseline". — [Game Developer, Postmortem: Age of Empires II: Age of Kings](https://gamedeveloper.com/design/postmortem-ensemble-studio-s-age-of-empires-ii-age-of-kings)
- [SECONDHAND, weak] An early design document reportedly considered a fifth gathered resource, Ore, to pay for military units, with gold paying for civilian units and technologies. — [TV Tropes, What Could Have Been: Age of Empires II](https://tvtropes.org/pmwiki/pmwiki.php/WhatCouldHaveBeen/AgeOfEmpiresII) (fan wiki, no primary source seen)
- [SECONDHAND, weak] A fan's account of a 1998 design document says gold mines were to be dropped and gold generated passively from harvesting other resources. Not shipped. — [Steam discussion](https://steamcommunity.com/app/813780/discussions/0/603042323028486390/?ctp=3)
- [PLAYER] Players describe gold and stone as "the most valuable ones since they are the rarest", and petition later Age games to "make gold scarce and trash units great again"; a recurring forum topic proposes a fifth resource. — [Steam discussion](https://steamcommunity.com/app/813780/discussions/0/603042323028486390/?ctp=3); [AoE forum, open letter](https://forums.ageofempires.com/t/another-open-letter-to-aoe-4-devs-some-mechanics-that-should-be-incorporated-from-aoe-2-that-were-left-out-in-aoe-3-tl-dr-make-gold-scarce-and-trash-units-great-again/124737); [AoE forum, Fifth resource](https://forums.ageofempires.com/t/fifth-resource/114019)

### Inferences
- AoE2 fits Casteel's "2 to 4 resources, about half plentiful and half scarce" pattern exactly: two renewable or abundant (food via farms, wood), two finite (gold, stone). Each has a mostly separate sink, which is why four does not feel redundant.
- The finite scarce resource creates a second game late on: when gold is gone, only units that cost food and wood remain affordable, and trade or relics become the only gold. Whether or not it was planned, players now treat this as a prized feature.
- If Ore was really considered and cut, then Ensemble looked at five and settled on four, and the team's own postmortem says the design was at risk of losing focus from too many features.

### Gaps
- No Sandy Petersen, Bruce Shelley or Mark Terrano statement found on resource count, trash units, or gold scarcity. "Trash units were designed so the late game survives gold running out" is a commonly repeated claim with no primary source found in this pass.
- The trash-unit definition page (Age of Empires fan wiki) was unreadable (HTTP 402). The specific units (commonly given as spearman line, skirmisher line, light cavalry line) are not sourced here.
- Nothing sourced on the market's design intent (exchange rates worsening with use, trade carts). No Designer Notes podcast or Ars Technica War Stories material was retrieved.

## Company of Heroes and Dawn of War: territory income and per-unit upkeep

### Takeaway
Relic replaced worker harvesting with income from held map points to push fighting out of bases; this is supported by one designer line (Dawn of War: an "economy based around a military") and by published analysis, but I did not retrieve a full designer explanation or any quote on per-unit manpower upkeep.

### Cited Findings
- [DATA] Company of Heroes has three resources from fixed map points, not gatherers: manpower for building and training units, munitions for abilities and upgrades, fuel for vehicles. Territories pay only when connected to the owner's headquarters, so supply lines can be cut. — [Giant Bomb, Company of Heroes](https://www.giantbomb.com/company-of-heroes/3030-18930/) [SECONDHAND]
- [ANALYSIS] Brendon Chung (Blendo Games), 30 May 2017: the territory system is "rules-light and possibilities-heavy"; resources flow only through connected territory, like an electrical line; it creates fights over small objectives and gives a reason to cut supply; most importantly it pushes players out of their bases so the loop for the whole match is push, expand, capture. — [Game Developer, On Company of Heroes](https://gamedeveloper.com/design/on-company-of-heroes)
- [DESIGNER, paraphrase] PC Gamer's making-of reports Relic's earlier Impossible Creatures used influence-based territory that grew around the base and enveloped resource points; it was unclear and looked poor, so the team moved to discrete territories. — [PC Gamer, The making of Company of Heroes](https://pcgamer.com/the-making-of-company-of-heroes-design-prototypes-and-the-donkeyschreck) [SECONDHAND; the article body would not load]
- [DESIGNER] Dawn of War designer Chris Degnan wrote that the team had a new resource system of "strategic points" to test the feasibility of "an economy based around a military." — search summary of a GameSpot designer diary/preview, [GameSpot preview](https://www.gamespot.com/pc/strategy/wh40kdawnofwar/preview_6102138.html) [SECONDHAND; exact page not confirmed]
- [DATA] Dawn of War: Strategic Points give Requisition with no harvesting units, which "takes the micromanaging out of resource gathering and puts a greater focus on combat". Points near the base decay in output, to push players to fight for map control. Power is a second resource from generators, which also decay. — [Giant Bomb, Strategic Point](https://giantbomb.com/wiki/Concepts/Strategic_Point); [StrategyWiki, Dawn of War Gameplay](https://strategywiki.org/wiki/Warhammer_40,000:_Dawn_of_War/Gameplay) [SECONDHAND]
- [DATA] Dawn of War II replaced free generator building with Power strategic points; for Dawn of War III Relic reportedly found players "didn't end up feeling a strong ownership of their points" in DoW2 and moved to one shared point type. — [Wayward Strategy, Legacy of War (2017)](https://waywardstrategy.com/2017/04/03/legacy-of-war/) [SECONDHAND]

### Inferences
- Relic kept two to three resources even after removing workers. Removing harvesting did not reduce the count; it moved the resource decision from "how many workers on what" to "which points to hold". Each resource still has one clear sink (bodies, abilities, vehicles).
- For a turn-based HoMM-like, mines and dwellings on the map already are territory income. The Relic lesson that applies is the connected-supply and decay idea: income tied to map position creates targets to raid.

### Gaps
- No source retrieved for Company of Heroes manpower upkeep (income reduced per unit fielded), its numbers, or any designer statement about it. This part of the question is unanswered.
- No direct Quinn Duffy or Josh Mosqueira quote on replacing workers with territory. A Quinn Duffy development diary exists on Shacknews ([link](https://www.shacknews.com/article/43390/company-of-heroes-diary)) and a GameSpot designer diary #6 ([link](https://www.gamespot.com/articles/company-of-heroes-designer-diary-6-combined-forces-and-battle-strategy/1100-6156515/)); neither was read.

## Other cases: Command & Conquer, Total Annihilation / Supreme Commander, Northgard, They Are Billions

### Takeaway
Evidence here is thin: I found analysis praising individual systems but no designer explanation of resource count for any of these games.

### Cited Findings
- [ANALYSIS] Casteel on Command & Conquer's single resource, Tiberium: "It's out on the map instead of tucked close to you where you can easily protect your workers." It also damages infantry and in C&C 3 slowly regrows. — [Wayward Strategy, 2019](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)
- [ANALYSIS] Casteel on Total Annihilation / Supreme Commander: using stored resources and energy to change unit costs and build times is "pure damn genius"; positional bonuses for structures are "woefully underutilized." — [Wayward Strategy, 2019](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)
- [DATA] Total Annihilation uses two unlimited resources, Metal and Energy; Supreme Commander uses Mass and Energy. A GOG retrospective frames this as keeping the economy simple by focusing on just two resources; that is the article's framing, not Chris Taylor's words. — [Total Annihilation Wiki](https://totalannihilation.fandom.com/wiki/Total_Annihilation); [GOG, The story of Supreme Commander](https://www.gog.com/en/news/the_story_of_supreme_commander_and_how_chris_taylor_redefined_realtime_strategy_games) [SECONDHAND]
- [ANALYSIS] Casteel warns against over-built resource chains, calling Earth 2150's two processing structures per faction "too rickety." — [Wayward Strategy, 2019](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)

### Inferences
- A single resource can carry a game if it is placed where it must be fought over (Tiberium). Position can do work that an extra resource type would otherwise do.
- Flow economies keep two resources but add depth through rates and storage, not types.

### Gaps
- No Chris Taylor statement on why two resources or on the flow economy (the PC Gamer making-of would not load).
- Nothing found for Northgard or They Are Billions with a designer explaining resource count. Not researched beyond the initial searches.
- No Westwood statement on the single-resource choice.

## General RTS design analysis: how many resources is right

### Takeaway
The only author I found addressing count directly is Brandon Casteel: popular RTS games use two to four resources, split between plentiful and scarce, and he argues that the design of each resource matters more than how many there are. I found no article or talk that argues for a specific "right" number.

### Cited Findings
- [ANALYSIS] Casteel (2015): in popular franchises such as Age of Empires or StarCraft, "the player will usually be tasked with collecting 2-4 or so resources", one or two plentiful and one or two scarce; "Typically, income flow with the 'scarce' resource ends up determining the player's overall access to high tech units." — [Wayward Strategy, Thought experiment: scarce-resource RTS](https://waywardstrategy.com/2015/02/23/thought-experiment-scarce-resource-rts/)
- [ANALYSIS] Casteel's own thought-experiment design uses two resources, both scarce: Scrap (collected, limited, scattered) and Power, which is "more a state than something that's collected and spent". On converting between resources: "There must be a time investment, and diminishing returns, on such an exchange." — [Wayward Strategy, 2015](https://waywardstrategy.com/2015/02/23/thought-experiment-scarce-resource-rts/)
- [ANALYSIS] Casteel (2019): "I don't think there is a solid universally good resource system that will work in any game." And: "There's so much out there besides green gas and blue crystals." He lists the jobs resources do: fund production and force choices about what to build next; shape map control; tie into combat; add optional strategic layers. — [Wayward Strategy, How do we improve resource harvesting in RTS games?](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)
- [ANALYSIS] Casteel (2020, 2014): resources force players to make choices about their core strategy; a strategy game without resources would effectively be a game without consequence. — [Wayward Strategy, The Tapestry of RTS Design: Upgrades and Research](https://waywardstrategy.com/2020/06/08/the-tapestry-of-rts-design-upgrades-and-research/); [Random thoughts on resource management in RTS](https://waywardstrategy.com/2014/12/18/random-thoughts-on-resource-management-in-rts/) [SECONDHAND, paraphrase]
- [PLAYER] A Wayward Strategy commenter suggests specialised resources let a player grow two tech paths in parallel; another suggests capping harvester numbers to tighten income. — [Wayward Strategy comments, 2019](https://waywardstrategy.com/2019/12/04/resource-harvesting-in-rts/)
- Two Game Developer articles appeared in search but were not read: "The impact of the economy in a real-time strategy game on its multiplayer level design" and "RTS economics and player agency". — [link 1](https://gamedeveloper.com/design/the-impact-of-the-economy-in-a-real-time-strategy-game-on-its-multiplayer-level-design); [link 2](https://gamedeveloper.com/game-platforms/rts-economics-and-player-agency)

### Inferences
- Summary table of what this research supports (counts from the cited data above; "job" is my reading):

| Game | Currencies | Extra constraint | Job split |
|---|---|---|---|
| Command & Conquer | 1 | none found | one resource, contested by position |
| StarCraft / SC2 | 2 | supply cap | plentiful (everything) + scarce (tech) |
| Total Annihilation / SupCom | 2 | none found | two flows, rate and storage matter |
| Warcraft III | 2 | food cap + upkeep tax on gold | gold (taxed), lumber, small armies around heroes |
| Company of Heroes | 3 | territory connection | bodies / abilities / vehicles |
| Age of Empires II | 4 | population | two abundant, two finite; each with its own sink |

- Every shipped example here sits at one to four currencies. Where the count exceeds two, each extra resource has a sink that is nearly exclusive (stone for defences, munitions for abilities, fuel for vehicles). No game in this set has two resources doing the same job.
- The recurring pattern is one resource that everything costs plus one or two scarce resources that gate the strong options. A five-resource game has to give three or four scarce resources each a distinct gate, or some will be interchangeable.
- Two of these games add a constraint that is not a currency (supply, upkeep). A daily wage for special characters is in that family: it limits how much power you can hold without adding a resource type. Warcraft III shows that such a tax both shrinks armies and concentrates attention on heroes.
- Designers changed amounts, thresholds and depletion (SC2 LotV, WC3 raising thresholds by 10 food in the expansion) far more readily than they changed the count. The count seems to be set early and then left alone.
- Caveat for the reader: these are real-time games, where each extra resource also costs player attention per second. That pressure is much weaker in a turn-based game, so the RTS range of one to four is a soft guide for HoMM-likes, not a ceiling.

### Gaps
- No GDC talk on RTS economy, no Designer Notes podcast episode, no Day[9] or Artosis commentary on gas, and no Reddit threads were retrieved. These suggested sources are simply not covered here, not searched and found empty.
- No source found that argues for a specific optimal number of resources. The "one plentiful plus scarce gates" pattern is Casteel's observation of existing games, not a tested rule.
- Coverage across the whole task rests heavily on one analyst (Casteel) and on 2020 retrospective interviews for Warcraft III.
