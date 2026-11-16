// test_skirmish.cpp — the battle skirmish (src/combat/Skirmish.h): a start
// zone that gives nothing (FieldSymmetry, the "symmetric" layout check, mirrored
// placement, the mirror match), the one price rule, the army check and the
// catalogue a setup screen shows.
#include "test_runner.h"
#include "combat/ArmySpec.h"
#include "combat/BattleLab.h"
#include "combat/CombatEngine.h"
#include "combat/CombatLayout.h"
#include "combat/CombatMap.h"
#include "combat/Skirmish.h"
#include "core/ResourceManager.h"
#include <cmath>
#include <map>
#include <algorithm>
#include <set>
#include <filesystem>
#include <fstream>
#include <sstream>

namespace {

std::string readFile(const std::string& path) {
    std::ifstream f(path);
    std::stringstream ss;
    ss << f.rdbuf();
    return ss.str();
}

bool has(const std::optional<std::string>& text, const std::string& part) {
    return text && text->find(part) != std::string::npos;
}

const CombatLayouts& fixtureLayouts() {
    static CombatLayouts l;
    static bool loaded = false;
    if (!loaded) { CHECK(!parseCombatLayouts(readFile("tests/fixtures/skirmish_layouts.json"), l)); loaded = true; }
    return l;
}

// The game's units with the fixture's abilities and classes on top.
const ResourceManager& registry() {
    static ResourceManager rm;
    static bool loaded = false;
    if (!loaded) {
        CHECK(!rm.load("data"));
        CHECK(!rm.loadAbilitiesFile("tests/fixtures/abilities.json"));
        CHECK(!rm.loadScClassesFile("tests/fixtures/sc_classes.json"));
        loaded = true;
    }
    return rm;
}

// A width x height layout with two columns a side, the enemy zone the player's image.
CombatLayout imaged(int width, int height) {
    CombatLayout l;
    l.id = "t" + std::to_string(width) + "x" + std::to_string(height);
    l.width = width; l.height = height;
    l.playerZone.clear(); l.enemyZone.clear(); l.fieldworkZone.clear();
    for (int col : {0, 1})
        for (int row = 0; row < height; ++row) l.playerZone.push_back(CombatMap::toHex(col, row));
    for (const HexCoord& c : l.playerZone) l.enemyZone.push_back(FieldSymmetry::image(width, height, c));
    return l;
}

ArmySpec cruths(bool characters) {
    ArmySpec army;
    army.pieces = {ArmyPiece::stack("woad_runner", 40), ArmyPiece::stack("cruth_slinger", 16), ArmyPiece::stack("painted_blade", 8),
                   ArmyPiece::stack("gododdin_rider", 4), ArmyPiece::stack("teulu", 2)};
    if (characters) {
        army.pieces.push_back(ArmyPiece::character("fx_defender", 2, {"bulwark"}));
        army.pieces.push_back(ArmyPiece::character("fx_booster", 2, {"inciter"}));
    }
    return army;
}

} // namespace

// ── The field's symmetry ──────────────────────────────────────────────────────

SUITE("Field symmetry — every size has one: a mirror for odd widths, a half turn for even") {
    for (int width : {11, 12, 13, 14})
        for (int height : {5, 6, 7}) {
            const CombatMap map(width, height);
            bool ok = true, leftToRight = true;
            for (const HexCoord& c : map.allHexes()) {
                const HexCoord image = FieldSymmetry::image(width, height, c);
                ok = ok && map.inBounds(image) && FieldSymmetry::image(width, height, image) == c;
                int col, row, icol, irow;
                CombatMap::toOffset(c, col, row);
                CombatMap::toOffset(image, icol, irow);
                leftToRight = leftToRight && icol == width - 1 - col;
                // A symmetry of the grid: neighbours stay neighbours, each direction in its image.
                for (int dir = 0; dir < 6; ++dir)
                    ok = ok && FieldSymmetry::image(width, height, c.neighbor(dir)) == image.neighbor(FieldSymmetry::imageDir(width, dir));
            }
            CHECK(ok);
            CHECK(leftToRight);
        }
    // An odd width keeps the row; an even one cannot (its columns sit half a hex apart).
    CHECK(FieldSymmetry::image(13, 7, CombatMap::toHex(0, 2)) == CombatMap::toHex(12, 2));
    CHECK(FieldSymmetry::image(12, 7, CombatMap::toHex(0, 2)) == CombatMap::toHex(11, 4));
    bool plainMirrorOnEvenWidth = true;   // would column c <-> 11-c, same row, keep neighbours? no
    for (int dir = 0; dir < 6 && plainMirrorOnEvenWidth; ++dir) {
        const HexCoord c = CombatMap::toHex(3, 3), n = c.neighbor(dir);
        int col, row;
        CombatMap::toOffset(n, col, row);
        plainMirrorOnEvenWidth = CombatMap::toHex(8, 3).distanceTo(CombatMap::toHex(11 - col, row)) == 1;
    }
    CHECK(!plainMirrorOnEvenWidth);
}

SUITE("Symmetric layouts — the open field and the 13 x 7 fixture are their own images") {
    CHECK(!symmetryProblem(CombatLayout::field()));
    CHECK(CombatLayout::field().symmetric);
    const CombatLayout* wide = fixtureLayouts().find("skirmish_13x7");
    REQUIRE(wide != nullptr);
    CHECK(wide->symmetric);   // the file claims it, so loading checked it
    CHECK(!symmetryProblem(*wide));
    // The game's own "field", if the data defines one, must be as even as the built-in one.
    const ResourceManager& rm = registry();
    if (const CombatLayout* shipped = rm.combatLayouts().find("field")) CHECK(!symmetryProblem(*shipped));
    // Built by the rule, any size passes: mirror (odd) or half turn (even).
    for (int width : {11, 12, 13, 14})
        for (int height : {5, 6, 7}) CHECK(!symmetryProblem(imaged(width, height)));
}

SUITE("Symmetric layouts — what breaks the image is a named error") {
    CombatLayout l = imaged(13, 7);
    // Zones: hex for hex in the same order (placement goes by zone order).
    std::swap(l.enemyZone[0], l.enemyZone[1]);
    CHECK(has(symmetryProblem(l), "combat layout 't13x7': not symmetric: enemy_zone[0] is [12, 1]"));
    CHECK(has(symmetryProblem(l), "mirror image (column c <-> width-1-c, same row) of player_zone[0] [0, 0] is [12, 0]"));
    l = imaged(13, 7);
    l.enemyZone.pop_back();
    CHECK(has(symmetryProblem(l), "player_zone has 14 hexes and enemy_zone 13"));
    // An even width needs the half turn: a plain mirror of the zone is not its image.
    l = imaged(12, 7);
    l.enemyZone.clear();
    for (const HexCoord& c : l.playerZone) {
        int col, row;
        CombatMap::toOffset(c, col, row);
        l.enemyZone.push_back(CombatMap::toHex(11 - col, row));
    }
    CHECK(has(symmetryProblem(l), "half-turn image (column c <-> width-1-c, row r <-> height-1-r)"));
    // Obstacles: each has a twin of its kind on its image.
    l = imaged(13, 7);
    l.obstacles.push_back({CombatMap::toHex(4, 2), "tree"});
    CHECK(has(symmetryProblem(l), "the obstacle 'tree' on [4, 2] has no twin of its kind on [8, 2]"));
    l.obstacles.push_back({CombatMap::toHex(8, 2), "stakes"});
    CHECK(has(symmetryProblem(l), "no twin of its kind"));
    l.obstacles.back().kind = "tree";
    CHECK(!symmetryProblem(l));
    l.obstacles.push_back({CombatMap::toHex(6, 3), "tree"});   // the middle column is its own image
    CHECK(!symmetryProblem(l));
    // The fieldwork zone: its own image, or clear of its image; never half of each.
    l = imaged(13, 7);
    for (int row = 0; row < 7; ++row) l.fieldworkZone.push_back(CombatMap::toHex(3, row));
    CHECK(!symmetryProblem(l));                                  // the player side's own
    l.fieldworkZone.push_back(CombatMap::toHex(9, 0));
    CHECK(has(symmetryProblem(l), "fieldwork_zone has"));
    for (int row = 1; row < 7; ++row) l.fieldworkZone.push_back(CombatMap::toHex(9, row));
    CHECK(!symmetryProblem(l));                                  // shared ground
    // An ambush is not an even fight.
    l = imaged(13, 7);
    l.firstMove = CombatLayout::FirstMove::EnemyFirst;
    CHECK(has(symmetryProblem(l), "first_move must be normal"));
}

SUITE("Symmetric layouts — a file that claims \"symmetric\" and is not does not load") {
    nlohmann::json file = nlohmann::json::parse(readFile("tests/fixtures/skirmish_layouts.json"));
    CombatLayouts out;
    CHECK(!parseCombatLayouts(file.dump(), out));
    auto& layout = file["layouts"][0];
    CHECK(layout.value("symmetric", false));
    std::swap(layout["enemy_zone"][0], layout["enemy_zone"][3]);
    CHECK(has(parseCombatLayouts(file.dump(), out), "combat layout 'skirmish_13x7': not symmetric: enemy_zone[0]"));
    // Without the claim the same layout is merely uneven: it loads (campaign layouts are authored).
    layout["symmetric"] = false;
    CHECK(!parseCombatLayouts(file.dump(), out));
    CHECK(!out.layouts[0].symmetric);
    CHECK(symmetryProblem(out.layouts[0]).has_value());
    layout.erase("symmetric");
    CHECK(!parseCombatLayouts(file.dump(), out));
}

SUITE("Start zones — two like armies stand as each other's images, characters and all") {
    const ResourceManager& rm = registry();
    const CombatLayout field = CombatLayout::field();
    for (const CombatLayout* layout : {&field, fixtureLayouts().find("skirmish_13x7")}) {
        REQUIRE(layout != nullptr);
        for (bool characters : {false, true}) {
            CombatArmy a, b;
            CHECK(!buildArmy(cruths(characters), rm, true, a));
            CHECK(!buildArmy(cruths(characters), rm, false, b));
            CombatEngine engine(a, b, 6, 7u, *layout, &rm.abilities());
            bool imagedPlaces = true;
            for (size_t i = 0; i < engine.playerArmy().stacks.size(); ++i)
                imagedPlaces = imagedPlaces && engine.enemyArmy().stacks[i].pos
                               == FieldSymmetry::image(layout->width, layout->height, engine.playerArmy().stacks[i].pos);
            CHECK(imagedPlaces);
        }
    }
}

// ── The mirror match ──────────────────────────────────────────────────────────

SUITE("Start zones — a mirror match is even: the player zone wins 50% +- 10 points of 400 battles") {
    // Two like stacks a side tie on initiative all the time, so whoever owns the
    // ties owns the battle: under "the player side wins ties" the player zone won
    // 10% of these on the field and 26% on 13 x 7 (600 battles each). Now a coin
    // gives them. 400 battles: one standard deviation is 2.5 points, the band four.
    // The big-N numbers for whole armies come from `battle_sim <data> mirror ...`.
    const ResourceManager& rm = registry();
    ArmySpec army;
    army.pieces = {ArmyPiece::stack("woad_runner", 20), ArmyPiece::stack("woad_runner", 20)};
    const int runs = 400;
    const CombatLayout* wide = fixtureLayouts().find("skirmish_13x7");
    REQUIRE(wide != nullptr);
    const CombatLayout field = CombatLayout::field();
    for (const CombatLayout* layout : {&field, wide}) {
        std::string error;
        const MatchTally tally = BattleLab::playMatch(rm, army, army, *layout, runs, 1, &error);
        CHECK(error.empty());
        CHECK_EQ(tally.runs, runs);
        CHECK_EQ(tally.unfinished, 0);
        std::cerr << "  (mirror match, " << layout->width << " x " << layout->height << ", " << runs
                  << " battles: the player-zone side won " << tally.winRate() * 100 << "%)\n";
        CHECK_NEAR(tally.winRate(), 0.5, 0.10);
    }
}

// ── The price rule ────────────────────────────────────────────────────────────

SUITE("Skirmish price — count x gold for troops, hire price x (1 + half per level above 1) for characters") {
    const ResourceManager& rm = registry();
    const UnitType* runner = rm.unit("woad_runner");
    const UnitType* archer = rm.unit("desert_archer");
    const SCClassDef* defender = rm.scClass("fx_defender");
    const SCClassDef* changer = rm.scClass("fx_changer");
    REQUIRE(runner && archer && defender && changer);
    CHECK_NEAR(Skirmish::kLevelPremium, 0.5, 1e-9);
    CHECK_EQ(Skirmish::stackCost(*runner, 20), 20 * runner->cost[Resource::Gold]);
    // Wood, stone and the rest are not charged: a skirmish has only gold.
    CHECK(archer->cost[Resource::Wood] > 0);
    CHECK_EQ(Skirmish::stackCost(*archer, 10), 10 * archer->cost[Resource::Gold]);
    CHECK(changer->unit.cost[Resource::Wood] > 0);
    CHECK_EQ(Skirmish::characterCost(*changer, 1), changer->unit.cost[Resource::Gold]);
    const int hire = defender->unit.cost[Resource::Gold];
    CHECK_EQ(hire, 600);
    CHECK_EQ(Skirmish::characterCost(*defender, 1), 600);
    CHECK_EQ(Skirmish::characterCost(*defender, 2), 900);
    CHECK_EQ(Skirmish::characterCost(*defender, 3), 1200);
    CHECK_EQ(Skirmish::characterCost(*defender, 5), 1800);
    ArmySpec army;
    army.pieces = {ArmyPiece::stack("woad_runner", 20), ArmyPiece::stack("desert_archer", 10),
                   ArmyPiece::character("fx_defender", 2, {"bulwark"})};
    const int cost = 20 * runner->cost[Resource::Gold] + 10 * archer->cost[Resource::Gold] + 900;
    CHECK_EQ(Skirmish::armyCost(army, rm), cost);
    CHECK_EQ(army.gold(rm), cost);   // one rule: ArmySpec::gold is the same function
    CHECK_EQ(Skirmish::pieceCost(ArmyPiece::stack("no_such_unit", 3), rm), 0);
}

SUITE("Skirmish check — the army rule, the purse, and what is not for sale") {
    const ResourceManager& rm = registry();
    ArmySpec army;
    army.pieces = {ArmyPiece::stack("woad_runner", 20), ArmyPiece::character("fx_defender", 2, {"bulwark"})};
    const int cost = Skirmish::armyCost(army, rm);
    Skirmish::Check c = Skirmish::check(army, rm, cost);
    CHECK(c.ok);
    CHECK_EQ(c.cost, cost);
    CHECK_EQ(c.left, 0);
    CHECK(c.error.empty());
    c = Skirmish::check(army, rm, cost + 250);
    CHECK(c.ok);
    CHECK_EQ(c.left, 250);
    c = Skirmish::check(army, rm, cost - 1);
    CHECK(!c.ok);
    CHECK_EQ(c.cost, cost);
    CHECK_EQ(c.left, -1);
    CHECK(has(c.error, "1 more than the " + std::to_string(cost - 1)));
    // The army rule, in ArmyRule's own words.
    ArmySpec three = army;
    three.pieces.push_back(ArmyPiece::character("fx_booster", 1));
    three.pieces.push_back(ArmyPiece::character("fx_displacer", 1));
    c = Skirmish::check(three, rm, 100000);
    CHECK(!c.ok);
    CHECK_EQ(c.error, ArmyRule::problem(1, 3));
    ArmySpec none;
    none.pieces = {ArmyPiece::character("fx_defender", 1)};
    CHECK_EQ(Skirmish::check(none, rm, 100000).error, ArmyRule::problem(0, 1));
    ArmySpec eight;
    for (int i = 0; i < 8; ++i) eight.pieces.push_back(ArmyPiece::stack("woad_runner", 1));
    CHECK_EQ(Skirmish::check(eight, rm, 100000).error, ArmyRule::problem(8, 0));
    // A character must be buildable: a level in range, a branch at every choice.
    ArmySpec open = army;
    open.pieces[1].branches.clear();
    c = Skirmish::check(open, rm, 100000);
    CHECK(!c.ok);
    CHECK_EQ(c.error, std::string("Shieldbearer at level 2 needs a path: Bulwark or Rallier."));   // names for the player
    CHECK_EQ(c.detail, std::string("class 'fx_defender': level 2 needs a branch: bulwark or rallier"));   // ids for a log
    ArmySpec empty = army;
    empty.pieces[0].count = 0;
    c = Skirmish::check(empty, rm, 100000);
    CHECK(!c.ok);
    CHECK(has(c.error, rm.unit(army.pieces[0].id)->name));
    CHECK(!has(c.error, army.pieces[0].id));
    CHECK(has(c.detail, army.pieces[0].id));
    ArmySpec unknown;
    unknown.pieces = {ArmyPiece::stack("no_such_unit", 3)};
    CHECK(has(Skirmish::check(unknown, rm, 100000).error, "no_such_unit"));
    // Campaign companions are not for hire.
    ArmySpec named = army;
    named.pieces.push_back(ArmyPiece::companion("ushari", 3));
    c = Skirmish::check(named, rm, 100000);
    CHECK(!c.ok);
    CHECK(has(c.error, "not for hire in a skirmish"));
}

SUITE("Skirmish catalogue — rule, factions with their troops and classes, layouts, budgets") {
    const ResourceManager& rm = registry();
    const nlohmann::json cat = Skirmish::catalog(rm);
    CHECK_EQ(cat["rule"]["slots"].get<int>(), ArmyRule::SLOTS);
    CHECK_EQ(cat["rule"]["max_specials"].get<int>(), ArmyRule::MAX_SPECIALS);
    const nlohmann::json* cruthsFaction = nullptr;
    const nlohmann::json* symmachy = nullptr;
    bool offersOthers = false, sorted = true;
    for (const auto& faction : cat["factions"]) {
        if (faction["id"] == "cruths") cruthsFaction = &faction;
        if (faction["id"] == "symmachy") symmachy = &faction;
        offersOthers = offersOthers || faction["id"] == "companion" || faction["id"] == "neutral" || faction["id"] == "";
        CHECK(!faction["units"].empty());
        for (size_t i = 1; i < faction["units"].size(); ++i)
            sorted = sorted && faction["units"][i - 1]["tier"].get<int>() <= faction["units"][i]["tier"].get<int>();
        for (const auto& unit : faction["units"]) {
            const UnitType* type = rm.unit(unit["id"].get<std::string>());
            REQUIRE(type != nullptr);
            CHECK(type->faction == faction["id"].get<std::string>());
        }
    }
    CHECK(!offersOthers);
    CHECK(sorted);
    REQUIRE(cruthsFaction && symmachy);
    CHECK_EQ((*cruthsFaction)["name"].get<std::string>(), std::string("Cruths"));
    CHECK_EQ((*cruthsFaction)["units"].size(), size_t(5));
    const auto& runner = (*cruthsFaction)["units"][0];
    const UnitType* type = rm.unit("woad_runner");
    CHECK_EQ(runner["id"].get<std::string>(), std::string("woad_runner"));
    CHECK_EQ(runner["cost_gold"].get<int>(), type->cost[Resource::Gold]);
    CHECK_EQ(runner["hitPoints"].get<int>(), type->hitPoints);
    CHECK_EQ(runner["attack"].get<int>(), type->attack);
    CHECK_EQ(runner["defense"].get<int>(), type->defense);
    CHECK_EQ(runner["minDamage"].get<int>(), type->minDamage);
    CHECK_EQ(runner["maxDamage"].get<int>(), type->maxDamage);
    CHECK_EQ(runner["speed"].get<int>(), type->speed);
    CHECK_EQ(runner["shots"].get<int>(), type->shots);
    CHECK_EQ(runner["name"].get<std::string>(), type->name);
    CHECK_EQ(runner["description"].get<std::string>(), type->description);
    // Classes sit with their faction: the fixture's defender and booster are Cruths.
    const nlohmann::json* defender = nullptr;
    for (const auto& cls : (*cruthsFaction)["classes"]) if (cls["id"] == "fx_defender") defender = &cls;
    REQUIRE(defender != nullptr);
    // (the fixture's two per faction, beside whatever classes the game's data has)
    size_t fixtureClasses = 0;
    for (const auto* faction : {cruthsFaction, symmachy})
        for (const auto& cls : (*faction)["classes"]) {
            const SCClassDef* known = rm.scClass(cls["id"].get<std::string>());
            REQUIRE(known != nullptr);
            CHECK(known->faction == (*faction)["id"].get<std::string>());
            fixtureClasses += cls["id"].get<std::string>().rfind("fx_", 0) == 0;
        }
    CHECK_EQ(fixtureClasses, size_t(4));
    CHECK_EQ((*defender)["style"].get<std::string>(), std::string("defender"));
    CHECK_EQ((*defender)["max_level"].get<int>(), 5);
    CHECK((*defender)["cost_gold_by_level"] == nlohmann::json({600, 900, 1200, 1500, 1800}));
    CHECK((*defender)["stats"]["hitPoints"].get<int>() > 0);
    // The tree says what a level and a branch give: ability id, name and description.
    const SCClassDef* def = rm.scClass("fx_defender");
    CHECK_EQ((*defender)["tree"].size(), def->tree.size());
    const auto& first = (*defender)["tree"][0];
    CHECK_EQ(first["level"].get<int>(), 1);
    REQUIRE(!first["abilities"].empty());
    const AbilityDef* aura = rm.abilities().find(first["abilities"][0]["id"].get<std::string>());
    REQUIRE(aura != nullptr);
    CHECK_EQ(first["abilities"][0]["name"].get<std::string>(), aura->name);
    CHECK_EQ(first["abilities"][0]["description"].get<std::string>(), aura->description);
    const auto& second = (*defender)["tree"][1];
    CHECK_EQ(second["choice"].size(), size_t(2));
    CHECK_EQ(second["choice"][0]["id"].get<std::string>(), std::string("bulwark"));
    CHECK(second["choice"][0].contains("abilities") && second["choice"][0].contains("stats"));
    CHECK_EQ((*defender)["tree"][2]["requires"].get<std::string>(), std::string("bulwark"));
    // An aura says what it gives (at the level the tree grants it) and whom; an active ability has no such entry.
    REQUIRE(first["abilities"][0]["kind"] == "aura");
    CHECK(first["abilities"][0]["aura"] == nlohmann::json({{"attack", 0}, {"defense", 2}, {"speed", 0}, {"damage_pct", 0},
                                                           {"radius", 1}, {"affects", "friends"}}));
    CHECK(second["choice"][0]["abilities"][0]["kind"] == "active");
    CHECK(!second["choice"][0]["abilities"][0].contains("aura"));
    // Layouts with what they are; the open field is always there and even.
    bool field = false;
    for (const auto& layout : cat["layouts"])
        if (layout["id"] == "field") {
            field = true;
            CHECK_EQ(layout["width"].get<int>(), 11);
            CHECK_EQ(layout["height"].get<int>(), 5);
            CHECK(layout["symmetric"].get<bool>());
        }
    CHECK(field);
    CHECK(!cat["budgets"].empty());
    for (const auto& gold : cat["budgets"]) CHECK(gold.get<int>() > 0);
}

SUITE("Skirmish catalogue — a layout and a faction are called what the data calls them") {
    // combat_layouts.json may give a layout a "name"; without one the catalogue shows the id.
    nlohmann::json layouts = nlohmann::json::parse(readFile("tests/fixtures/skirmish_layouts.json"));
    REQUIRE(!layouts["layouts"].empty());
    const std::string renamed = layouts["layouts"][0]["id"].get<std::string>(), plain = "unnamed";
    layouts["layouts"][0]["name"] = "The Long Meadow";
    layouts["layouts"].push_back(layouts["layouts"][0]);
    layouts["layouts"][1]["id"] = plain;
    layouts["layouts"][1].erase("name");
    CombatLayouts named;
    REQUIRE(!parseCombatLayouts(layouts.dump(), named));
    REQUIRE(named.find(renamed) != nullptr && named.find(plain) != nullptr);
    CHECK_EQ(named.find(renamed)->name, std::string("The Long Meadow"));
    CHECK(named.find(plain)->name.empty());
    // units.json may name its factions ("factions": [{"id", "name"}]); without that, the id capitalised.
    namespace fs = std::filesystem;
    const fs::path dir = fs::temp_directory_path() / "umm_skirmish_names";
    fs::remove_all(dir);
    fs::create_directories(dir);
    for (const auto& entry : fs::directory_iterator("data"))
        if (entry.is_regular_file()) fs::copy_file(entry.path(), dir / entry.path().filename());
    nlohmann::json units = nlohmann::json::parse(readFile("data/units.json"));
    units["factions"] = {{{"id", "cruths"}, {"name", "The Cruth Warbands"}}};
    std::ofstream(dir / "units.json") << units.dump();
    std::ofstream(dir / "combat_layouts.json") << layouts.dump();
    ResourceManager rm;
    REQUIRE(!rm.load(dir.string()));
    REQUIRE(rm.factionName("cruths") != nullptr);
    CHECK(rm.factionName("symmachy") == nullptr);
    const nlohmann::json cat = Skirmish::catalog(rm);
    bool cruths = false, symmachy = false, meadow = false, others = false;
    for (const auto& faction : cat["factions"]) {
        cruths |= faction["id"] == "cruths" && faction["name"] == "The Cruth Warbands";
        symmachy |= faction["id"] == "symmachy" && faction["name"] == "Symmachy";
    }
    for (const auto& layout : cat["layouts"]) {
        if (layout["id"] == renamed) meadow = layout["name"] == "The Long Meadow";
        else if (layout["id"] == plain) others = layout["name"] == plain;
    }
    CHECK(cruths);
    CHECK(symmachy);
    CHECK(meadow);
    CHECK(others);
    fs::remove_all(dir);
}

SUITE("Skirmish suggest — a legal army that spends the gold, by ArmyRule, and not always the same one") {
    const ResourceManager& rm = registry();
    for (const std::string faction : {"cruths", "symmachy", "shariw"}) {
        for (int budget : Skirmish::kBudgets) {
            std::set<std::string> different;
            for (uint32_t seed = 1; seed <= 30; ++seed) {
                const Skirmish::Suggestion made = Skirmish::suggest(rm, faction, budget, seed);
                REQUIRE(made.check.ok);
                CHECK(made.check.cost <= budget);
                CHECK_EQ(made.check.cost, Skirmish::armyCost(made.army, rm));
                CHECK(ArmyRule::legal(made.army.stacks(), made.army.specials()));
                // It spends the gold: what is left would not buy one more of its cheapest troop.
                int cheapest = 0, characters = 0;
                std::string key;
                bool specialsLast = true, seenSpecial = false;
                for (const ArmyPiece& piece : made.army.pieces) {
                    key += piece.id + ":" + std::to_string(piece.count) + " ";
                    if (piece.special()) {
                        seenSpecial = true;
                        REQUIRE(piece.kind == ArmyPiece::Kind::ClassCharacter);
                        const SCClassDef* cls = rm.scClass(piece.id);
                        REQUIRE(cls != nullptr);
                        CHECK_EQ(cls->faction, faction);
                        CHECK_EQ(piece.level, 1);
                        characters += Skirmish::pieceCost(piece, rm);
                        continue;
                    }
                    specialsLast = specialsLast && !seenSpecial;
                    const UnitType* unit = rm.unit(piece.id);
                    REQUIRE(unit != nullptr);
                    CHECK_EQ(unit->faction, faction);
                    CHECK(piece.count >= 1);
                    const int price = Skirmish::stackCost(*unit, 1);
                    cheapest = cheapest ? std::min(cheapest, price) : price;
                }
                CHECK(specialsLast);
                CHECK(made.check.left < cheapest);
                CHECK(characters <= budget * Skirmish::kSuggestCharacterShare);
                // The same call, the same army.
                const Skirmish::Suggestion again = Skirmish::suggest(rm, faction, budget, seed);
                std::string same;
                for (const ArmyPiece& piece : again.army.pieces) same += piece.id + ":" + std::to_string(piece.count) + " ";
                CHECK_EQ(same, key);
                different.insert(key);
            }
            CHECK(different.size() >= (faction == "shariw" ? 5u : 10u));   // of 30 seeds (three kinds of troops and no classes vary less)
        }
    }
    // Both factions with classes do bring characters, and not always the same ones.
    std::set<std::string> hired;
    for (uint32_t seed = 1; seed <= 30; ++seed)
        for (const ArmyPiece& piece : Skirmish::suggest(rm, "cruths", 3500, seed).army.pieces)
            if (piece.special()) hired.insert(piece.id);
    CHECK(hired.size() >= 3);
    // A purse too small for a character still buys troops; one too small for a troop buys nothing, and says so.
    // (Both purses come from the prices loaded, not from numbers written here.)
    int cheapestTroop = 0, cheapestHire = 0;
    for (const UnitType* unit : rm.unitsByTier())
        if (unit->faction == "cruths") cheapestTroop = cheapestTroop ? std::min(cheapestTroop, Skirmish::stackCost(*unit, 1)) : Skirmish::stackCost(*unit, 1);
    for (const auto& [id, cls] : rm.scClasses())
        if (cls.faction == "cruths") cheapestHire = cheapestHire ? std::min(cheapestHire, Skirmish::characterCost(cls, 1)) : Skirmish::characterCost(cls, 1);
    REQUIRE(cheapestTroop > 1 && cheapestHire > cheapestTroop);
    const Skirmish::Suggestion poor = Skirmish::suggest(rm, "cruths", cheapestHire - 1, 1);
    CHECK(poor.check.ok);
    CHECK_EQ(poor.army.specials(), 0);
    const Skirmish::Suggestion broke = Skirmish::suggest(rm, "cruths", cheapestTroop - 1, 1);
    CHECK(!broke.check.ok);
    CHECK(broke.army.pieces.empty());
    CHECK(has(broke.check.error, std::to_string(cheapestTroop - 1) + " gold buys no troops"));
    for (const std::string nobody : {"no_such_faction", "companion", ""}) {
        const Skirmish::Suggestion none = Skirmish::suggest(rm, nobody, 3500, 1);
        CHECK(!none.check.ok);
        CHECK(none.army.pieces.empty());
        CHECK(!none.check.error.empty());
    }
}

// The game's own abilities.json and sc_classes.json, nothing from the fixtures:
// what a player's opponent really fights with. Nothing below names a price, a
// range or a bonus: what a class should carry is read from the tree loaded.
SUITE("Shipped classes — every class builds at every level, down every path, with all its tree grants") {
    ResourceManager rm;
    REQUIRE(!rm.load("data"));
    int built = 0;
    for (const auto& [id, cls] : rm.scClasses()) {
        // The paths: one option per choice node, in every combination.
        std::vector<const SCClassDef::Node*> choices;
        for (const auto& node : cls.tree) if (!node.choice.empty()) choices.push_back(&node);
        size_t paths = 1;
        for (size_t i = 0; i < choices.size(); ++i) paths *= choices[i]->choice.size();
        for (int level = 1; level <= cls.maxLevel; ++level) {
            for (size_t path = 0; path < paths; ++path) {
                std::vector<std::string> branches;
                std::set<std::string> expected;
                size_t pick = path;
                bool repeat = false;   // the same army as an earlier path: its choices are all above this level
                for (const SCClassDef::Node* node : choices) {
                    const size_t option = pick % node->choice.size();
                    pick /= node->choice.size();
                    if (node->level > level) { repeat = repeat || option != 0; continue; }
                    branches.push_back(node->choice[option].id);
                    expected.insert(node->choice[option].grant.abilities.begin(), node->choice[option].grant.abilities.end());
                }
                if (repeat) continue;
                for (const auto& node : cls.tree) {
                    if (node.level > level) continue;
                    if (!node.needsBranch.empty() && std::find(branches.begin(), branches.end(), node.needsBranch) == branches.end()) continue;
                    expected.insert(node.grant.abilities.begin(), node.grant.abilities.end());
                }
                CombatUnit unit;
                const auto error = buildScUnit(cls, level, branches, true, rm.abilities(), unit);
                if (error) std::cerr << "  (" << id << " level " << level << ": " << *error << ")\n";
                REQUIRE(!error);
                ++built;
                // Every ability the tree gives on this path, each once, and no other.
                CHECK_EQ(unit.abilities.size(), expected.size());
                CHECK_EQ(unit.cooldowns.size(), unit.abilities.size());
                for (const std::string& ability : expected) {
                    const AbilityDef* def = rm.abilities().find(ability);
                    REQUIRE(def != nullptr);
                    CHECK(unit.abilityIndex(ability) >= 0);
                    // An aura reaches somebody at this level, wherever in the tree it was granted.
                    if (def->kind == AbilityDef::Kind::Aura) CHECK(auraSummary(*def, level).radius >= 1);
                }
                // It can be hired: the check takes it for exactly its price beside one troop.
                ArmySpec army;
                army.pieces = {ArmyPiece::stack("woad_runner", 1), ArmyPiece::character(id, level, branches)};
                const int cost = Skirmish::armyCost(army, rm);
                CHECK(Skirmish::check(army, rm, cost).ok);
                CHECK(!Skirmish::check(army, rm, cost - 1).ok);
            }
        }
    }
    CHECK(built > 0);
}

SUITE("Shipped classes — the AI uses every level-1 active ability in skirmish battles") {
    ResourceManager rm;
    REQUIRE(!rm.load("data"));
    const CombatLayout* wide = rm.combatLayouts().find("skirmish_13x7");
    REQUIRE(wide != nullptr);
    // Abilities known to lie unused as authored go here with the reason: the test then says so instead of
    // failing, until the data changes. None now (drag_out left the list when it got range 6 and its -3 defence).
    const std::set<std::string> dormant = {};
    const int battles = 20;   // each way
    // A plausible purse of troops for each faction that has classes (about 3,000 gold).
    std::map<std::string, ArmySpec> troops;
    troops["cruths"].pieces = {ArmyPiece::stack("woad_runner", 12), ArmyPiece::stack("cruth_slinger", 8),
                               ArmyPiece::stack("painted_blade", 4), ArmyPiece::stack("gododdin_rider", 1)};
    troops["symmachy"].pieces = {ArmyPiece::stack("levy_spearman", 12), ArmyPiece::stack("desert_archer", 8),
                                 ArmyPiece::stack("armoured_warrior", 4), ArmyPiece::stack("rider_archer", 1)};
    int actives = 0;
    for (const auto& [id, cls] : rm.scClasses()) {
        REQUIRE(troops.count(cls.faction));   // a new faction's classes need an army here
        // The class beside its faction's troops, against the other faction's.
        ArmySpec own = troops.at(cls.faction);
        const ArmySpec& foe = troops.at(cls.faction == "cruths" ? "symmachy" : "cruths");
        own.pieces.push_back(ArmyPiece::character(id, 1));
        std::string error;
        const AbilityTally asPlayer = BattleLab::abilityUse(rm, own, foe, *wide, battles, 1, &error);
        const AbilityTally asEnemy  = BattleLab::abilityUse(rm, foe, own, *wide, battles, 1, &error);
        REQUIRE(error.empty());
        for (const auto& [ability, use] : asPlayer.byId) {
            ++actives;
            const int used = use.battles[0] + asEnemy.byId.at(ability).battles[1];
            const int uses = use.uses[0] + asEnemy.byId.at(ability).uses[1];
            std::cerr << "  (" << cls.name << ", " << ability << ": used in " << used << " of " << 2 * battles << " battles, "
                      << uses << " uses"
                      << (dormant.count(ability) ? "; known to lie unused as authored" : "") << ")\n";
            if (dormant.count(ability)) continue;
            CHECK(used >= 2);
        }
    }
    CHECK(actives >= 3);   // the level-1 signatures that are not auras
}
