# Design literature on resource systems and in-game economies: how many resources should a small HoMM3-like skirmish game have?

Source-quality key used throughout:
- **[PRIMARY-PUB]** published book, thesis, magazine column or conference talk, read directly (or its author-hosted reprint).
- **[PRIMARY-BLOG]** a named designer's own blog post, read directly. Opinion, not peer-reviewed.
- **[SECONDARY]** someone else's summary of a published source; I did not read the original wording.
- **[SEARCH-SNIPPET]** seen only as a search-result excerpt; wording not verified on the page.

Headline for the report writer: **no source I found states a number.** The literature gives tests a resource must pass (distinct job, distinct source, its own sink, a "taut" chain) and a cost side (cognitive burden, balancing effort). The argument for a count has to be built from those tests, not quoted.

---

## 1. Adams & Dormans, "Game Mechanics: Advanced Game Design" (2012) and the Machinations framework

### Takeaway
The framework says the dynamics of an economy come from its feedback structure, not from how many resource types it has; the patterns most relevant to this game are **dynamic engine** (mines/towns you invest in), **static friction** (a flat wage) versus **dynamic friction** (upkeep that scales with the player's power), and **attrition** (combat). Dormans explicitly says a dynamic engine "probably needs to be balanced by some pattern implementing negative feedback", and that a flat (static) drain does *not* do that job: it makes the snowball worse.

### Cited Findings

Core vocabulary (book, Chapter 5 sample, pp. 95-96) [PRIMARY-PUB]:
- "Sources are nodes that create resources." A source's production rate "is a fundamental property of a source". — [Adams & Dormans, Game Mechanics ch. 5 sample PDF, p. 95](https://ptgmedia.pearsoncmg.com/imprint_downloads/peachpit/peachpit/samplechapters/0321820274/0321820274_gamemechanics_ch05section.pdf)
- "Drains are nodes that consume resources; a resource that goes into a drain disappears permanently." "Drains are useful for representing processes that remove resources from an economy permanently." — [same PDF, pp. 95-96](https://ptgmedia.pearsoncmg.com/imprint_downloads/peachpit/peachpit/samplechapters/0321820274/0321820274_gamemechanics_ch05section.pdf)
- "Converters convert one resource into another ... Converters act exactly as a drain that triggers a source, consuming one resource to produce another." — [same PDF, p. 96](https://ptgmedia.pearsoncmg.com/imprint_downloads/peachpit/peachpit/samplechapters/0321820274/0321820274_gamemechanics_ch05section.pdf)
- The book names "the four economic functions (sources, drains, converters, and traders)", discussed in Chapter 4 ("Four Economic Functions"). — [same PDF, ch. 5](https://ptgmedia.pearsoncmg.com/imprint_downloads/peachpit/peachpit/samplechapters/0321820274/0321820274_gamemechanics_ch05section.pdf)
- A game's economy is "ultimately determined by the flow of tangible, intangible, and abstract resources", and feedback structures "determine much of the dynamic behavior" of the system. — [same PDF, ch. 5 introduction](https://ptgmedia.pearsoncmg.com/imprint_downloads/peachpit/peachpit/samplechapters/0321820274/0321820274_gamemechanics_ch05section.pdf)

Converter vs trader (Dormans' PhD thesis "Engineering Emergence", 2012, ch. 4) [PRIMARY-PUB]:
- "from the perspective of an individual player, converters and traders will almost have the same function: pass a number of resources to it, and get a number of other resources in return. Yet, there is an important difference ... Using a converter resources are actually consumed and produced, and therefore the total number of resources in the game might change. Whereas with a trader the number of resources always stays the same". — [Dormans, Engineering Emergence, ch. 4 (near fig. 4.15)](https://eprints.illc.uva.nl/id/document/11998)

On "how many" (rules, resources, feedback loops) [PRIMARY-PUB]:
- "It is impossible to exactly quantify how many rules a game should have ... A particular number of rules could be too few for one game and too many for another. The balance a game should seek to strike is between the number of gameplay options the rules create on the one hand and the cognitive burden it requires to understand or operate those rules on the other." He then applies Saint-Exupery: perfection is reached "when there is nothing left to take away". — [Dormans, Engineering Emergence, ch. 2, approx. p. 34](https://eprints.illc.uva.nl/id/document/11998)
- "most games that display interesting, emergent gameplay feature multiple, but not too many, feedback loops." — [Dormans, Engineering Emergence, ch. 8 Conclusions, p. 199](https://eprints.illc.uva.nl/id/document/11998)
- Example of deliberate reduction: the serious game Get H2O "reduces the number of resources and rules to a relative simple set. The game uses three main resources: money, houses and clean water." — [Dormans, Engineering Emergence, ch. 2](https://eprints.illc.uva.nl/id/document/11998)
- **Closest published statement on merging similar resources**: "In the Get H2O example many similar resources that are needed on a daily basis are replaced by just one: water. The feedback structure that entails having access to these resources is pretty much unchanged. The number of feedback loops, for example, is not affected. In fact, the game emphasizes these structural features, by taking away unnecessary detail. By reducing the number of elements in a game system the cognitive burden of the player in keeping track of all these elements is also reduced, allowing the player to focus more on these features and the strategic interaction that they allow". Reduction done well "reduces the number of elements in a system without affecting its structural complexity and emergent properties too much." — [Dormans, Engineering Emergence, ch. 2, pp. 38-39](https://eprints.illc.uva.nl/id/document/11998)
- Feedback loops should be characterised by "type, effect, speed, range, investment, return and durability", not just positive/negative. — [Dormans, Engineering Emergence, section 4.12, p. 106](https://eprints.illc.uva.nl/id/document/11998)

Patterns (thesis Appendix B, which is the earlier version of the book's pattern library) [PRIMARY-PUB]:
- **Dynamic engine**: "When using a dynamic engine one must be careful not to create a dominant strategy either by favoring the long term strategy, or by making the costs for the long term strategy to high." Its signature: players "invest at first, appearing to make little progress. After a certain point, the player will start to make progress and needs to try and do so at the quickest possible pace." It "probably needs to be balanced by some pattern implementing negative feedback, such as any form of friction". "The dynamic friction and attrition patterns are good ways to balance a dynamic engine." — [Dormans, Engineering Emergence, App. B (dynamic engine), pp. 221-223](https://eprints.illc.uva.nl/id/document/11998)
- **Static friction** (B.5): "A drain automatically consumes resources produced by the player." It "tends to accentuate the typical gameplay signature of the dynamic engine because it makes upgrades of the static engine more valuable as the friction is not affected by the number of upgrades, current energy levels, or players' progress." "Constant static friction is the easiest to understand and most predictable". Use it "to create a mechanism that counters production, but which can eventually be overcome by the players." — [Dormans, Engineering Emergence, App. B.5, pp. 229-231](https://eprints.illc.uva.nl/id/document/11998)
- **Dynamic friction** (B.6): "Dynamic friction counteracts production but adapts to the performance of the player. Dynamic friction is a very typical application of negative feedback in a game." "Use dynamic friction to balance games where resources are produced too fast." "Use dynamic friction to create a mechanism that counters production that automatically scales with players' progress or power." "Fast positive feedback and low [sic; slow] negative feedback seems to be the most frequently encountered combination." Example given: Civilization city growth, where growing cities need more food and more happiness. — [Dormans, Engineering Emergence, App. B.6, pp. 231-234](https://eprints.illc.uva.nl/id/document/11998)
- **Attrition** (B.7): "For attrition to work it is best that players must invest some sort of resource into attack that could also be spend otherwise. Without this investment attrition simply becomes race to destroy each other with little or no strategic choices." — [Dormans, Engineering Emergence, App. B.7, pp. 234-237](https://eprints.illc.uva.nl/id/document/11998)
- **Trade** (B.10): "To implement a successful trading mechanism, multiple tradable resources are required, and the production rates of these resources must fluctuate or at least be different among players. Trading only works when there is an imbalance in the distribution of resources among the trading parties. It also helps to include many actions that consume the tradable resources and to create actions that consume resources of mutliple types". Trade "introduces negative feedback that does not really slow down the game but usually helps trailing players catch up". Catan is the worked example. — [Dormans, Engineering Emergence, App. B.10, pp. 242-244](https://eprints.illc.uva.nl/id/document/11998)
- **Converter engine**: "more steps increase the difficulty, fewer steps reduce the difficulty ... With too few steps in the system, the advantages of the converter engine are limited and one might consider replacing it with a dynamic engine." — [Dormans, Engineering Emergence, App. B (converter engine), p. 225](https://eprints.illc.uva.nl/id/document/11998)
- **SimWar case study** (thesis 4.11): simulating 1000 games per tweak, Dormans found "the balance between rushing and turtling strategy is mostly affected by the balance between production and offensive units, and little by the balance between offensive and defensive units"; even making defence a poor buy, "the turtle strategy remained dominant". Simulation with artificial players is "a valuable tool in identifying dominant strategies and testing the balance". — [Dormans, Engineering Emergence, section 4.11, pp. 100-105](https://eprints.illc.uva.nl/id/document/11998)

Book-only patterns (book ch. 7 / appendix; seen only through a third-party summary) [SECONDARY]:
- **Static engine**: "Produces a steady flow of resources over time"; players "must decide how to spend resources without much long-term planning"; predictable balance, little long-term strategy. — [third-party summary of Adams & Dormans ch. 7](https://library-sigma-mauve.vercel.app/details/game-design/mechanics/Internal-Economy-Design-Patterns)
- **Stopping mechanism**: "Reduce the effectiveness of a mechanism every time it is activated"; counters dominant strategies and weakens positive feedback. — [same summary](https://library-sigma-mauve.vercel.app/details/game-design/mechanics/Internal-Economy-Design-Patterns)
- **Slow cycle**: a mechanism that "cycles through different states slowly, creating periodic changes to the game's mechanics"; adds variation, counters dominant strategies, forces periodic adaptation. — [same summary](https://library-sigma-mauve.vercel.app/details/game-design/mechanics/Internal-Economy-Design-Patterns)
- **Playing style reinforcement**: slow constructive feedback so the game "gradually adapts to the player's preferred playing style"; can encourage min-maxing that becomes dominant; switching styles wastes earlier investment. — [same summary](https://library-sigma-mauve.vercel.app/details/game-design/mechanics/Internal-Economy-Design-Patterns)
- **Arms race**: players "invest resources to improve their offensive and defensive capabilities"; contested upgrade resources keep games from running too long. — [same summary](https://library-sigma-mauve.vercel.app/details/game-design/mechanics/Internal-Economy-Design-Patterns)
- The book's pattern list (appendix) does include Playing Style Reinforcement and Slow Cycle alongside Attrition and the engine/friction patterns. — [Ernest Adams' book page](https://designersnotebook.com/Books/Game_Mechanics/game_mechanics.htm)

### Inferences
- The current game maps directly onto these patterns: towns giving flat gold per day = **static engine**; capturing mines = **dynamic engine** (invest effort/army to raise income); a hired special character's fixed daily wage = **static friction**. Per Dormans B.5, static friction does not counter the snowball and in fact makes income upgrades relatively more valuable. The late-game gold surplus is the predicted "gameplay signature" of a dynamic engine with no dynamic friction.
- The literature's prescribed fix is **dynamic friction**: a drain whose rate scales with the player's power (army size, number of towns, number of heroes), or a **stopping mechanism** (each repeat purchase costs more). These are fixes to the drain side, and are independent of the number of resource types.
- By the framework's own logic, a resource type earns its place only if it adds a distinct feedback loop or distinct source/drain. Four mine resources with the same source type (mine, flat per day) and the same drain type (building/unit costs) are structurally one loop drawn four times.
- Trade pattern condition ("production rates ... must fluctuate or at least be different among players") gives a test for a marketplace: it only creates decisions if map control makes players' resource mixes unequal.

### Gaps
- I could not read Chapter 4 ("Internal Economy") of the book directly (O'Reilly returned 403), so its definitions of tangible/intangible/abstract resources, and whatever it says on StarCraft/Warcraft-style economies, are not quoted here. Whether the book makes any statement on resource *count* is unverified; the thesis (same author, same year) explicitly declines to quantify.
- Slow Cycle, Playing Style Reinforcement, Stopping Mechanism and Arms Race wording comes from a third-party summary site, not the book; page numbers unknown. The thesis has "Escalating Complications" where the book has "Escalating Challenge", so the two pattern lists differ slightly.
- No passage found on Warcraft III upkeep as a Machinations example.

---

## 2. Sid Meier's "interesting decisions" and Soren Johnson's writing

### Takeaway
Meier supplies the test each resource must pass (does it create a trade-off that is situational and not always answered the same way?), plus an explicit instruction to cut. Johnson supplies two directly usable principles: a 13-resource game is only justified when "every resource ... had a unique profile regarding how it was made and why it might become valuable", and scaling maintenance was Civ IV's deliberate cure for runaway expansion.

### Cited Findings

Sid Meier, "Interesting Decisions", GDC 2012 (via Game Developer's contemporaneous report; the talk itself is on GDC Vault) [SECONDARY report of PRIMARY talk]:
- "Games are a series of interesting decisions" (Meier restating his 1989 line). — [Game Developer, GDC 2012 report](https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions); talk at [GDC Vault](https://gdcvault.com/play/1015756/Interesting)
- What is *not* interesting: a choice where the player always picks the same option, or picks at random. "It's easier to look at it as what is not an interesting decision". — [Game Developer report](https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions)
- Reported characteristics: trade-offs; "Good decisions are situational."; personal (expresses play style); persistent; risk vs reward; short vs long term. — [Game Developer report](https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions)
- "Be ruthless in terms of cutting things out"; the report says Meier estimated a third or more of ideas get removed. Also: "It's almost worth erring on the side of providing the player with too much information". — [Game Developer report](https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions)
- Complexity balance (paraphrase in the report): stacked complicated decisions make players feel out of control; sparse simple ones bore them. — [Game Developer report](https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions)
- Reported Meier line on repetition: "something that's interesting you do once doesn't mean it's something interesting to do ten times." [SEARCH-SNIPPET] — [CivFanatics thread on the lecture](https://forums.civfanatics.com/threads/interesting-decisions-sid-meiers-gdc-2012-lecture.459731)

Soren Johnson, "OTC Designer Notes #4: Resources" (Offworld Trading Company, 13 resources) [PRIMARY-BLOG]:
- "A game with 13 resources would not be very interesting if all 13 resources are basically different flavors of the same thing. Thus, when building the resource tree, we had to think about what purpose each resource served." — [Designer Notes, OTC #4](https://www.designer-notes.com/otc-designer-notes-4-resources/)
- "Thus, every resource in the game had a unique profile regarding how it was made and why it might become valuable." — [Designer Notes, OTC #4](https://www.designer-notes.com/otc-designer-notes-4-resources/)
- Jobs were assigned by role: Steel = "the primary construction material, used to create almost all of the buildings"; Water/Food/Oxygen = life support; Fuel = transport; Plastics/Electronics/Glass = "cash crops that were not particularly useful to the player"; Power = "could not be stockpiled". — [Designer Notes, OTC #4](https://www.designer-notes.com/otc-designer-notes-4-resources/)
- A resource was replaced for lacking a role: "One concern was Aluminum, which wasn't a particularly interesting resource as it didn't lead to any secondary resources." And: "Plastics, on the other hand, really didn't have a purpose if the price was not high." — [Designer Notes, OTC #4](https://www.designer-notes.com/otc-designer-notes-4-resources/)
- "we had learned that the game was more interesting if costs were in resources, not in cash". — [Designer Notes, OTC #4](https://www.designer-notes.com/otc-designer-notes-4-resources/)
- Asymmetry among primaries is treated as a virtue: "making one resource potentially free creates an interesting bit of asymmetry among the primary resources". [SEARCH-SNIPPET] — [Designer Notes, OTC series](https://www.designer-notes.com/otc-designer-notes-4-resources/)

Soren Johnson, "Water Finds a Crack", Game Developer magazine, March 2011, p. 32 (author's reprint) [PRIMARY-PUB]:
- "Given the opportunity, players will optimize the fun out of a game." — [GD Column 17: Water Finds a Crack](https://www.designer-notes.com/game-developer-column-17-water-finds-a-crack/); issue listing in [GDM March 2011 PDF](https://media.gdcvault.com/GD_Mag_Archives/GDM_March_2011.pdf)
- "Water finds a crack" = "any hole a player can possibly find in the game's design will be inevitably abused over and over." — [GD Column 17](https://www.designer-notes.com/game-developer-column-17-water-finds-a-crack/)
- The expansion snowball example: "50 size-2 cities are more powerful than 5 size-20 cities." Civ IV's fix was "a per-city maintenance cost that scaled with the total number of cities." — [GD Column 17](https://www.designer-notes.com/game-developer-column-17-water-finds-a-crack/)
- Civ rules that waste overflow "inadvertently encourage" micromanagement; fix was carrying overflow forward. — [GD Column 17](https://www.designer-notes.com/game-developer-column-17-water-finds-a-crack/)

Civ IV maintenance, corroboration [SECONDARY, SEARCH-SNIPPET]:
- Each new city "will, at some point, not only give you the maintenance expenses for it but also raise the maintenance costs of other cities"; Johnson described it as putting "some pressure on civilizations that expand a little bit faster than what might be good for them at that time." — [Apolyton, Civilization 4 overall design](https://apolyton.net/articles/civilization-news/civ4/gameplay-concepts/9313032-civilization-4-overall-design)

### Inferences
- Meier's "always pick the same option" test applied to resources: if a player would always take any mine of wood/stone/obsidian/crystal regardless of situation, and always spend them the moment a building unlocks, then having four of them creates no decision that one "materials" resource would not.
- Johnson's "unique profile" has two halves: *how it is made* and *why it becomes valuable*. The current four mine resources share the first half (mine, per day). To justify all four, the second half (what each is spent on) must differ sharply, e.g. one for town building, one for elite units, one for magic/items, one for special-character costs.
- Johnson's "costs in resources, not in cash" finding is an argument *for* keeping non-gold resources (they stop gold from being the only number that matters), and a pointer for the surplus: give late-game purchases resource costs or route gold through a scarce resource.
- Civ IV's scaling maintenance is a published precedent for making a wage/upkeep scale with size instead of being flat; it is dynamic friction in Dormans' terms.

### Gaps
- I did not watch or read a transcript of Meier's talk; the characteristics list is from a press report. One site attributes a neat definition to Meier ("choices where the outcome isn't obvious, the trade-offs are real...") that no other source reproduces; I excluded it as unreliable.
- Nothing found from Johnson specifically on Civ IV strategic vs luxury (happiness/health) resources as a design rationale; what I know of that system is from play, not a citable design text. Likewise no Johnson text found on "theme vs mechanics" applied to resource count.
- Old World (Johnson's later game, four stockpiled resources plus orders) may have relevant designer notes; not searched.

---

## 3. Daniel Cook (value chains), Schell, Koster, Burgun, Garfield

### Takeaway
Cook's "value chains" is the most directly applicable framework found: a resource is only valued for the sink it leads to, chains must be kept "taut" (sinks slightly larger than sources), trickle income must be paired with repeatable sinks, and a new currency is justified when it isolates a chain so it can be balanced without disturbing the others. Schell frames the same choice as an explicit design question: universal currency or specialised ones?

### Cited Findings

Daniel Cook, "Value chains: a method for creating and balancing faucet-and-drain game economies", Lost Garden, Dec 2021 [PRIMARY-BLOG]:
- Value is downstream: "Value for a particular action comes from how it facilitates subsequent activities." A node "creates demand and value for players to engage with earlier nodes in the chain." — [Lost Garden, Value Chains, ch. 1-2](https://lostgarden.com/2021/12/12/value-chains/)
- Chains end in an "anchor node representing player motivations"; without that link "you'll very likely end up with disconnected nodes of isolated atomic meaning." — [Lost Garden, Value Chains, ch. 1](https://lostgarden.com/2021/12/12/value-chains/)
- Surplus kills motivation: "When players have an excess of a resource, they are less economically motivated to engage with the production nodes of its value chain." When "there's no use for those pooled resources, people stop caring." — [Lost Garden, Value Chains, ch. 2](https://lostgarden.com/2021/12/12/value-chains/)
- Source types and their growth ("power"): capped (constant), **trickle** (fixed rate per period, linear, "can cause excess" as it accumulates), grind (linear, variable), **investment** (positive feedback, treat as exponential), random. Sink types: fixed (one-off), repeatable (linear), exponential (cost rises each step), competitive (largest spender wins). — [Lost Garden, Value Chains, ch. 2 step 2](https://lostgarden.com/2021/12/12/value-chains/)
- Balancing rule: "have lower power sources feed into equal or higher power sinks." "The chain should always be pulled somewhat taut." Pairings: capped source with fixed sink; trickle source with repeatable sink; grind/investment source with exponential or competitive sink. — [Lost Garden, Value Chains, ch. 2 step 3](https://lostgarden.com/2021/12/12/value-chains/)
- On count: in the parallel-chains architecture "Each value chain needs its own resources that are not used in other value chains", which the article notes increases inventory and cognitive load. — [Lost Garden, Value Chains, ch. 3](https://lostgarden.com/2021/12/12/value-chains/)
- Undifferentiated inputs (two sources of the same thing): players "only care if the two sources are perfectly equal"; otherwise they ignore the worse one. Alternative: "it can be far more robust to use multiple differentiated input resources." — [Lost Garden, Value Chains, ch. 3](https://lostgarden.com/2021/12/12/value-chains/)
- Lock-and-key resources (a scarce key choosing among several locks) "always ensure a strong pull (and a taut chain)." Overflow: excess from a capped chain can be routed into another chain. — [Lost Garden, Value Chains, ch. 3](https://lostgarden.com/2021/12/12/value-chains/)
- Why separate currencies help tuning (Cook, 2022 thread): "If one area of the economy is imbalanced, you can tweak sources and sinks for that unique currency. And not imbalance other areas." [SEARCH-SNIPPET] — [Thread Reader, Daniel Cook](https://threadreaderapp.com/user/danctheduck)

Jesse Schell, "The Art of Game Design", Lens of Economy and Lens of Meaningful Choices [PRIMARY-PUB via the author's studio site / SECONDARY reproduction]:
- Lens of Economy questions: "How can my players earn money? Should there be other ways?" / "What can my players buy? Why?" / "Is money too easy to get? Too hard? How can I change this?" / "Are choices about earning and spending meaningful ones?" / "Is a universal currency a good idea in my game, or should there be specialized currencies?" — [Schell Games, The Lens of Economy](https://schellgames.com/blog/the-lens-of-economy)
- Lens #32 Meaningful Choices asks whether the player has the right number of choices, whether fewer "would make the game clearer", and "Are there any dominant strategies in my game?" [SECONDARY] — [CIRCA wiki reproduction of Schell's lenses](https://circa.cs.ualberta.ca/index.php/CIRCA:The_Art_of_Game_Design_-_Jesse_Schell)

Garfield / Elias / Gutschera, "Characteristics of Games" (MIT Press, 2012) [SEARCH-SNIPPET of table of contents only]:
- The book has a dedicated section "4.2 Characteristic: Snowball and Catch-Up" in Chapter 4 "Games as Systems" (p. 106). — [The Video Game Library entry](https://www.thevideogamelibrary.org/book/characteristics-of-games)

Marc LeBlanc, "Tools for Creating Dramatic Game Dynamics", in Salen & Zimmerman (eds.), The Game Design Reader (MIT Press, 2006), pp. 438-459 [SECONDARY student summaries only]:
- Drama needs uncertainty plus inevitability; negative feedback keeps the contest close but "can also cause game to stagnate"; positive feedback amplifies a lead and drives the game to a conclusion. — [student summary 1](https://gamesdesignwithamallett.blogspot.com/2011/11/dramatic-game-mechanics-tools.html); [student summary 2](https://gameofdesign.blogspot.com/2011/11/notes-tools-on-creating-dramatic-game.html)

### Inferences
- Classifying the current economy in Cook's terms: town gold and mine output are **trickle** sources that grow with territory, so in aggregate they behave like an **investment** (exponential-ish) source; the sinks (buildings, each bought once) are **fixed** sinks; recruitment is a repeatable sink only while weekly growth lasts; the wage is a repeatable sink of constant size. Cook's pairing rule (investment source needs an exponential or competitive sink) is violated, and his text predicts exactly the reported symptom: once fixed sinks are exhausted, gold pools and "people stop caring".
- Cook's remedies that fit a single-match strategy game: an **exponential sink** (each further hero, level, or upgrade costs more), a **competitive sink** (outbidding the rival for something), or **overflow** (convert surplus gold into another chain at a poor rate).
- Cook's "undifferentiated inputs" point is the strongest published statement against keeping four interchangeable mine resources: if two resources feed the same sinks in the same way, players only notice whether they are equal. His "differentiated inputs" point is the argument for keeping more than one: purchases needing *different combinations* make chains interdependent and map control meaningful.
- Schell's last question is the exact question posed here; he treats it as a per-game judgement, not a rule.

### Gaps
- **Raph Koster**: nothing specific on resource count retrieved. (His "Theory of Fun" and his blog on MMO economies would be the places to look; not searched for lack of budget.)
- **Keith Burgun**: no source retrieved on his resource-design views. Not searched specifically.
- **Garfield et al.**: only the table of contents was confirmed. The book's actual treatment of snowball/catch-up (e.g. its distinction between positive feedback that ends games and catch-up features) is not quoted; do not attribute specific wording to it.
- **LeBlanc**: only student blog summaries seen; they disagree in detail. Treat as an indication of the argument, not as quotation.
- Cook's article does not discuss converters/markets between currencies, and lists player-to-player trade as an open question, so it gives no direct support for "a resource that is always exchangeable for gold is just gold".

---

## 4. Board-game design thinking on number of resource types and currencies

### Takeaway
Board-game sources converge on "few resources, each with one or two clear jobs", and observe (without proving) that around five is a common ceiling; the only explicit rule of thumb found is Level 99's "one or two distinct purposes" per resource. Dormans' analysis of Catan shows *why* Catan can carry five: unequal, fluctuating production plus recipes that need several types make trade meaningful.

### Cited Findings
- "Your resources should have one or two distinct purposes or functions." "When a player acquires a resource, they should know pretty well what purpose it will eventually be used for". "If a player can't make this mental link, they'll be unable to form strategies around acquiring and spending resources." (David Talton, Level 99 Games design guidelines, section 3.4, 13 June 2024) [PRIMARY-BLOG, publisher's design guideline] — [Level 99 Games, 3.4 Each Resource's Purpose is Clear](https://www.level99games.com/blogs/news/3-4-each-resource-s-purpose-is-clear)
- "Games with many different resources that relate to each other in complex or layered ways are both difficult to design and understand"; "it's very easy for imbalances to sneak into such complex systems"; "Each resource in a game needs a reason for being in the game". [SEARCH-SNIPPET, blog] — [League of Gamemakers, Game Elements: Resources](https://www.leagueofgamemakers.com/game-elements-resources/)
- A designer blog observes that most games with resources have five, argues "balancing a 7-resource game is more than twice as complicated as balancing a 5-resource game", and counts subsets: four types give 15 combinations, six give 63, seven give 127, which "seems like too much for the human brain to handle". This is the author's opinion, untested. [SEARCH-SNIPPET; the page returned 404 when fetched, so author and wording are unverified] — [Why Do So Many Games Have Five Resources?](https://rhombus-garlic-j74r.squarespace.com/blog/why-do-so-many-games-have-five-resources)
- A dead-resource failure mode reported by a hobby designer: "during the game, some of the resources starts accumulating. They are no longer a factor. Since another resource is dictating how many units a player can buy." [SEARCH-SNIPPET, forum] — [BGDF forum, multiple resources](https://bgdf.com/forum/game-creation/design-theory/multiple-resources)
- Catan as analysed by Dormans [PRIMARY-PUB]: Catan is "an uncertain dynamic engine"; "The randomness of these engines is partly countered by allowing all players to trade resources"; "The exchange rate is set by in mutual agreement and usually determined by the availability, accessibility of the resource and the position of the player." Trade needs "multiple tradable resources" whose production differs among players and "actions that consume resources of mutliple types". — [Dormans, Engineering Emergence, App. B.10, pp. 242-244](https://eprints.illc.uva.nl/id/document/11998)
- Engelstein & Shalev, "Building Blocks of Tabletop Game Design" (CRC Press; 2nd ed. 2022, 3rd ed. listed 2026): the Economics chapter is Chapter 7, between Uncertainty and Auctions, and each mechanism entry includes a definition, diagram, discussion of use in published games and implementation considerations. [publisher listing only] — [Routledge, 2nd edition](https://www.routledge.com/Building-Blocks-of-Tabletop-Game-Design-An-Encyclopedia-of-Mechanisms/Engelstein-Shalev/p/book/9781032015811)
- RTS commentary (Brandon "Wayward" Casteel, Wayward Strategy, a critic's blog) [PRIMARY-BLOG]: the count of resource types is "really beside the point"; what matters is how each is generated and spent. In Age of Empires, wood goes mostly to "production and economy", stone to "defenses", gold is the "tech" resource, food drives population and army. Warning: "complex systems don't necessarily create depth", and "the added complexity of Warcraft 3 hasn't bought commensurate depth". — [Wayward Strategy, Food, Gold and Beyond](https://waywardstrategy.com/2021/11/20/food-gold-and-beyond)
- Range of counts in shipped RTS games cited across these sources: 1 (Command & Conquer, Halo Wars), 2 (Iron Harvest), 4 (Age of Empires), 13 (Offworld Trading Company). — [Wayward Strategy](https://waywardstrategy.com/2021/11/20/food-gold-and-beyond); [GameDev.net thread](https://www.gamedev.net/forums/topic/595844-multiple-vs-one-resource/?page=0); [Designer Notes OTC #4](https://www.designer-notes.com/otc-designer-notes-4-resources/)

### Inferences
- The Age of Empires mapping (each resource tied to a different branch of spending: economy / defence / tech / army) is the cleanest shipped model of "each resource has a distinct job" and is a usable template: with 4-5 resources, name the one branch each resource gates.
- Five is defensible on precedent (Catan, and HoMM-like games) but only under Catan's conditions: uneven access between players and multi-resource recipes. Without those, the same sources argue for fewer.
- The "one or two purposes" rule and Cook's "undifferentiated inputs" warning point the same way: a resource the player cannot name the purpose of is dead weight.

### Gaps
- **Engelstein / Ludology**: no entry text from "Building Blocks" (e.g. Income, Upkeep, Market, Resource-to-move entries) and no Ludology episode content was retrieved. Do not cite specific claims to them.
- **Mark Rosewater "strings/knobs"**: not found; see section 5 for what was found of his complexity framework.
- No published board-game source found stating a numeric limit on resource types. The "five resources" piece is a single blog whose page I could not open.
- Catan's own designer rationale for five resources: not found.

---

## 5. Cognitive-load arguments: how many independent resources can players track?

### Takeaway
There is no game-specific empirical evidence for a resource-count limit; the available argument is by analogy from working-memory research (roughly four chunks, per Cowan 2001, not Miller's seven) and from designers' "depth vs complexity" reasoning. Evidence here is thin and should be presented as reasoned argument, not finding.

### Cited Findings
- Cowan (2001), "The magical number 4 in short-term memory", Behavioral and Brain Sciences: Miller's seven "was meant more as a rough estimate and a rhetorical device than as a real capacity limit"; "A single, central capacity limit averaging about four chunks is implicated". [PRIMARY-PUB, abstract via search snippet] — [Cowan 2001, Cambridge University Press](https://www.cambridge.org/core/product/44023F1147D4A1D44BDC0AD226838496)
- Caveat: chunk capacity depends on the material and on expertise (familiar groupings become one chunk), and some experiments find about two chunks. [SECONDARY encyclopaedia summary] — [Wikipedia, The Magical Number Seven, Plus or Minus Two](https://wikipedia.com/wiki/Hrair_limit)
- Dormans frames rule count as a trade between "the number of gameplay options the rules create" and "the cognitive burden it requires to understand or operate those rules". [PRIMARY-PUB] — [Dormans, Engineering Emergence, ch. 2, approx. p. 34](https://eprints.illc.uva.nl/id/document/11998)
- Cook notes that giving every value chain its own resource raises inventory and cognitive load. [PRIMARY-BLOG] — [Lost Garden, Value Chains, ch. 3](https://lostgarden.com/2021/12/12/value-chains/)
- Mark Rosewater (Magic: The Gathering head designer): "I divide complexity into three categories: comprehension complexity, board complexity, and strategic complexity." For beginners, "comprehension complexity is more important ... than board complexity, which is more important than strategic complexity"; "strategic complexity is awesome, because strategic complexity is mostly hidden." Lenticular design hides complexity "in places invisible to the less experienced player". [podcast transcript, SEARCH-SNIPPET] — [Drive to Work #126 transcript](https://dtwtranscripts.blogspot.com/2015/02/5302014-episode-126-lenticular-design.html?m=1); article at [Making Magic, Lenticular Design (2014)](https://magic.wizards.com/en/articles/archive/making-magic/lenticular-design-2014-03-31)
- Extra Credits, "Depth vs. Complexity" (Season 5, Ep. 19, aired January 2013) exists and is the usual reference for "complexity is the price paid for depth"; I found no transcript. — [Penny Arcade forum listing of the episode](https://forums.penny-arcade.com/discussion/172211/patv-wednesday-january-16-2013-extra-credits-season-5-ep-19-depth-vs-complexity)
- Meier (reported): tune "how many choices exist, how impactful they are, how much information is shown". [SECONDARY] — [Game Developer GDC 2012 report](https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions)

### Inferences
- A resource bar is on screen, so the load is not *remembering* five numbers; it is *planning* with them (holding several costs, incomes and shortfalls in mind at once). Cowan's roughly-four-chunks figure suggests that planning across five independent stockpiles sits at or just above comfortable capacity unless resources chunk together (e.g. "gold" + "building materials" + "rare").
- In Rosewater's terms, each extra resource type adds *comprehension* and *board* complexity (visible to beginners, the costly kind) and only adds *strategic* complexity if it has a distinct job. A lenticular approach would be: few visible resources, with depth coming from what they are spent on.
- Any claim of the form "players can only track N resources" is an extrapolation; the cited psychology does not test game resources.

### Gaps
- No empirical study found (CHI PLAY, FDG, DiGRA, IEEE CoG) measuring player comprehension or decision quality against number of resource types. I searched generally, not exhaustively by venue.
- Extra Credits episode wording not verified (no transcript; many result pages were spam).
- Rosewater's original "New World Order" article was not opened; one secondary source says it used "surface complexity" where later sources say "comprehension complexity".

---

## 6. Academic work: economy balance, upkeep as negative feedback, and sinks for late-game surplus (including MMO faucet/sink literature)

### Takeaway
The academic/MMO literature agrees on the mechanism (income without matching sinks produces inflation, i.e. worthless currency) and on the remedy (add sinks, preferably desirable ones, rather than cutting income), and Dormans' thesis gives a simulation-based method for testing it. Direct academic work on upkeep in single-match strategy games was not found; the support is Dormans' dynamic-friction pattern plus Civ IV as a practitioner case.

### Cited Findings
- Dormans' thesis is itself the main academic source: dynamic friction "is a very typical application of negative feedback in a game", used "to balance games where resources are produced too fast" and to make a counter to production that "automatically scales with players' progress or power". — [Dormans, Engineering Emergence (University of Amsterdam PhD, 2012), App. B.6](https://eprints.illc.uva.nl/id/document/11998)
- Method: automated play of 1000 simulated matches per parameter change exposed a dominant (turtling) strategy and showed which cost actually governed it (production vs offence, not offence vs defence). — [Dormans, Engineering Emergence, section 4.11](https://eprints.illc.uva.nl/id/document/11998)
- A peer-reviewed short paper describes Machinations as representing resource flows and "foregrounding the feedback structures that might exist within the game system". [SEARCH-SNIPPET] — [Dormans, AAAI workshop paper on Machinations](https://cdn.aaai.org/ojs/12477/12477-52-16005-1-2-20201228.pdf)
- Lehdonvirta & Castronova, "Virtual Economies: Design and Analysis" (MIT Press, 2014), as summarised by a reader: economies are managed through faucets, sinks and transformations; designers often fail by not building sinks early, making inflation inevitable; cutting player income causes backlash, so prefer expensive, high-demand sinks; sinks can be judged on efficacy, adjustability and user acceptance, and "the most effective sinks are often the least acceptable" because players dislike losing assets. [SECONDARY book summary; not the book's wording] — [Antoine Buteau, Virtual Economies book summary](https://www.antoinebuteau.com/virtual-economies-book-summary/)
- An academic paper (arXiv) notes inflation in virtual economies is often "caused by a lack of 'gold sinks', which are in-game mechanisms to remove currency from circulation", such as taxes or fees. [SEARCH-SNIPPET] — [arXiv 2210.07970](https://arxiv.org/pdf/2210.07970.pdf)
- Practitioner case of scaling upkeep as negative feedback on expansion: Civ IV's "per-city maintenance cost that scaled with the total number of cities" (Johnson). [PRIMARY-PUB column] — [GD Column 17: Water Finds a Crack](https://www.designer-notes.com/game-developer-column-17-water-finds-a-crack/)
- Cook's sink taxonomy (fixed / repeatable / exponential / competitive) and rule that investment sources need exponential or competitive sinks. [PRIMARY-BLOG] — [Lost Garden, Value Chains](https://lostgarden.com/2021/12/12/value-chains/)

### Inferences
- MMO inflation and single-match late-game surplus are the same structural fault (faucet outpaces sinks) with different symptoms: in an MMO prices rise; in a skirmish the currency simply stops constraining decisions. The MMO remedy "desirable, expensive sinks rather than reduced income" transfers; the acceptance point transfers too (players resent punitive drains, so a wage that scales should buy something visible).
- Candidate sink shapes for this game, each traceable to a cited pattern: scaling wages/upkeep with army or hero count (dynamic friction, Civ IV precedent); escalating prices for repeat purchases such as extra heroes or stat upgrades (stopping mechanism / Cook's exponential sink); gold-to-resource conversion at a loss (converter / Cook's overflow); bidding against the rival for mercenaries or artefacts (Cook's competitive sink).
- Dormans' SimWar method is directly usable here: the project already has headless battle/demo simulation, so the "does late-game gold still bind?" question can be tested by simulation rather than argued.

### Gaps
- No DiGRA / FDG / CHI PLAY / IEEE CoG paper found that studies upkeep or maintenance mechanics in strategy games, or resource-type count, empirically. Searched by topic keywords only.
- **Castronova / Lehdonvirta primary text** not read; the points above are a third party's summary and may not reflect the book's wording or emphasis.
- **EVE Online economist reports** (monthly economic reports, faucet/sink charts): not retrieved.
- **Warcraft III upkeep** (income tax that rises with army supply) is the best-known shipped example of dynamic friction in an RTS, but I found no design-literature source analysing it; the only mention retrieved was a critic's remark that WC3's added complexity "hasn't bought commensurate depth" ([Wayward Strategy](https://waywardstrategy.com/2021/11/20/food-gold-and-beyond)).

---

## 7. Explicit rules of thumb on resource count

### Takeaway
No designer in the retrieved literature gives a number. The rules that exist are qualitative tests: one or two clear purposes per resource, a unique production-and-demand profile per resource, a taut source-sink chain per resource, and "nothing left to take away".

### Cited Findings
- "Your resources should have one or two distinct purposes or functions." (Talton, Level 99 Games) [PRIMARY-BLOG] — [Level 99 Games 3.4](https://www.level99games.com/blogs/news/3-4-each-resource-s-purpose-is-clear)
- "every resource in the game had a unique profile regarding how it was made and why it might become valuable"; resources that are "different flavors of the same thing" make a game uninteresting. (Johnson) [PRIMARY-BLOG] — [Designer Notes OTC #4](https://www.designer-notes.com/otc-designer-notes-4-resources/)
- A resource without a downstream use has no value: "Value for a particular action comes from how it facilitates subsequent activities"; with excess, "people stop caring". (Cook) [PRIMARY-BLOG] — [Lost Garden, Value Chains](https://lostgarden.com/2021/12/12/value-chains/)
- Two sources of an undifferentiated resource: players "only care if the two sources are perfectly equal". (Cook) [PRIMARY-BLOG] — [Lost Garden, Value Chains, ch. 3](https://lostgarden.com/2021/12/12/value-chains/)
- Separate currencies are a tuning tool: imbalance in one "unique currency" can be fixed without unbalancing other areas. (Cook) [SEARCH-SNIPPET] — [Thread Reader, Daniel Cook](https://threadreaderapp.com/user/danctheduck)
- "It is impossible to exactly quantify how many rules a game should have"; the balance is gameplay options against cognitive burden; perfection is "when there is nothing left to take away". (Dormans) [PRIMARY-PUB] — [Dormans, Engineering Emergence, ch. 2, approx. p. 34](https://eprints.illc.uva.nl/id/document/11998)
- "Is a universal currency a good idea in my game, or should there be specialized currencies?" (Schell, posed as a question, not answered) [PRIMARY-PUB lens] — [Schell Games, Lens of Economy](https://schellgames.com/blog/the-lens-of-economy)
- The number of types is "really beside the point" compared with how each is generated and spent. (Casteel) [PRIMARY-BLOG] — [Wayward Strategy](https://waywardstrategy.com/2021/11/20/food-gold-and-beyond)
- "Be ruthless in terms of cutting things out". (Meier, reported) [SECONDARY] — [Game Developer GDC 2012 report](https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions)
- Traders vs converters: with a trader "the number of resources always stays the same"; to the individual player the two look alike. (Dormans) [PRIMARY-PUB] — [Dormans, Engineering Emergence, ch. 4](https://eprints.illc.uva.nl/id/document/11998)

### Inferences
- A defensible composite test, each clause traceable to a source above. Keep a resource only if: (1) the player can say what it is for, in one or two purposes (Talton); (2) its source *or* its demand differs from every other resource's (Johnson); (3) its sinks stay slightly larger than its sources for the whole match (Cook); (4) removing it would remove a decision, not just a number (Meier, Dormans/Saint-Exupery).
- Applied to the current five: gold passes (1) and (2) but fails (3) late. Wood/stone/obsidian/crystal share a source profile, so they pass only if their *spending* profiles are made distinct. If they cannot be given four distinct jobs, the literature supports merging to two or three (e.g. a common building material plus one or two rare gate resources), which also lands under the roughly-four-chunks planning argument. If they *can* be given distinct jobs and map access is uneven, five is consistent with Catan and Age of Empires precedent.
- "A resource that is always exchangeable for gold is just gold" was **not found as a quotation**. It can be *derived* from Dormans (a trader conserves resources and looks like a converter to the player) and Cook (undifferentiated inputs collapse to "which is cheaper"), and should be presented as an inference: a marketplace with cheap, unlimited conversion erases the distinction between resource types, so exchange must be lossy, limited, or position-dependent (as Catan's negotiated rates are) for types to stay distinct.

### Gaps
- No source gives a numeric recommendation or range for strategy games; the "about five" observation rests on one unverifiable blog page and on precedent.
- No design-literature source found that analyses Heroes of Might and Magic III's seven-resource economy (gold, wood, ore, and four rares tied to faction dwellings) specifically. That analysis, if another researcher has it, would be the closest precedent for this game.
- The quotations from Rosewater, Cook's thread, League of Gamemakers and the BGDF forum were seen only as search excerpts; verify wording before quoting in a final report.
