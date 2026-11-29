// test_determinism.cpp — one seed, one game. A seeded battle and a seeded run of
// adventure steps are played twice in this process and must match to the last
// survivor; the balance harness reads numbers that may only move when the rules
// or the data do. (Across processes: godot/native/tests.cpp runs demo_bot twice.)
#include "test_runner.h"
#include "adventure/AdventureSession.h"
#include "combat/CombatAI.h"
#include "combat/CombatEngine.h"
#include "core/ResourceManager.h"
#include <set>
#include <unordered_map>
#include <unordered_set>

namespace {

using Stack = AdventureSession::Stack;

std::string show(const AdventureSession::AutoResult& r) {
    std::string out = r.attackerWon ? "won" : "lost";
    for (const auto& s : r.attacker) out += " a:" + s.id + "x" + std::to_string(s.count);
    for (const auto& s : r.defender) out += " d:" + s.id + "x" + std::to_string(s.count);
    for (const auto& id : r.fallen)  out += " fell:" + id;
    return out;
}

// A session started from a file (so it can be saved), on an empty field.
AdventureSession fieldSession(uint32_t seed) {
    WorldMap map;
    map.clear(6);
    map.placeObject({{-4, 0}, ObjType::Town, "Home", 1});
    const std::string path = scratchPath("raids_test_determinism_map.json");
    CHECK(!map.saveJson(path));
    AdventureSession s;
    CHECK(!s.start(path, "data", "", seed));
    return s;
}

const std::vector<Stack> kSpears = {{"levy_spearman", 30}, {"cruth_slinger", 8}};
const std::vector<Stack> kWolves = {{"grey_wolf", 16}};

// The same close fight, n times in a row.
std::vector<std::string> fights(AdventureSession& s, int n) {
    std::vector<std::string> out;
    for (int i = 0; i < n; ++i) out.push_back(show(s.autoBattle(kSpears, kWolves)));
    return out;
}

// A whole battle on the engine alone: every event the AI's turns produce.
std::string engineBattle(const ResourceManager& rm, uint32_t seed) {
    CombatArmy a, d;
    a.isPlayer = true;
    a.stacks.push_back(CombatUnit::make(rm.unit("levy_spearman"), 30, true));
    a.stacks.push_back(CombatUnit::make(rm.unit("cruth_slinger"), 8, true));
    d.stacks.push_back(CombatUnit::make(rm.unit("grey_wolf"), 16, false));
    d.stacks.push_back(CombatUnit::make(rm.unit("woad_runner"), 12, false));
    CombatEngine engine(std::move(a), std::move(d), 6, seed);
    std::string log;
    auto units = [&] {
        for (const auto* army : {&engine.playerArmy(), &engine.enemyArmy()})
            for (const auto& u : army->stacks)
                log += std::to_string(u.count) + "@" + std::to_string(u.pos.q) + "," + std::to_string(u.pos.r)
                     + "i" + std::to_string(u.initiativeRoll) + " ";
        log += "| ";
    };
    units();
    for (int n = 0; n < 4000 && !engine.isOver(); ++n) { CombatAI::takeTurn(engine); units(); }
    return log + (engine.result() == CombatResult::PlayerWon ? "player" : "enemy");
}

// A few days on a production map, played by rule: walk at each object in turn,
// fight what stands in the way with the engine, take the first answer the story
// accepts, sleep. Returns everything that happened and the save at the end.
std::string adventureDays(uint32_t seed) {
    const std::string base = "data/maps/ch1_1_2_camps";
    AdventureSession s;
    CHECK(!s.start(base + ".json", "data", base + ".encounters.json", seed, base + ".triggers.json"));
    s.setArmy({{"woad_runner", 24}, {"cruth_slinger", 10}, {"painted_blade", 3}});
    std::string log;
    auto settle = [&] {
        for (int guard = 0; guard < 20; ++guard) {
            if (s.scenario().awaitingChoice()) {
                bool chose = false;
                for (const auto& o : s.scenario().choice().value("options", Scenario::Json::array()))
                    if (!s.scenario().choose(s, o.value("id", ""))) { log += "chose " + o.value("id", "") + "\n"; chose = true; break; }
                if (chose) continue;
            }
            if (s.pendingEncounter() && !s.encounterAwaitsChoice()) {
                const HexCoord at = *s.pendingEncounter();
                std::vector<Stack> foes;
                if (auto e = s.encounterAt(at))
                    for (const auto& g : Scenario::Json::parse(e->guardsJson)) foes.push_back({g.at("id"), g.at("count")});
                auto r = s.autoBattle(s.army(), foes, s.battleCompanions(), s.armyBonus(), nullptr, s.encounterAt(at)->layout);
                log += "battle " + show(r) + "\n";
                s.setArmy(r.attacker);
                s.companionsFell(r.fallen, !r.attackerWon);
                s.resolveEncounter(r.attackerWon, r.defender);
                continue;
            }
            if (s.pendingChest()) { log += s.claimChest(true) + "\n"; continue; }
            break;
        }
    };
    settle();
    size_t next = 0;
    const auto& objects = s.map().objects();
    for (int day = 0; day < 8 && !s.won() && !s.lost() && !s.army().empty(); ++day) {
        for (int leg = 0; leg < 4 && next < objects.size(); ++leg) {
            const HexCoord before = s.heroPos();
            s.travel(objects[next].pos);
            settle();
            if (s.heroPos() == objects[next].pos || s.heroPos() == before) ++next;   // arrived, or no way: the next one
            if (s.moves() < 1) break;
        }
        log += "day " + std::to_string(s.day()) + " hero " + std::to_string(s.heroPos().q) + "," + std::to_string(s.heroPos().r) + "\n";
        for (const auto& l : s.scenario().drainLines()) log += l.speaker + ": " + l.text + "\n";
        log += s.endDay() + "\n";
        settle();
    }
    return log + s.saveState().dump();
}

// A Shariw town in the middle with a gold mine four hexes to either side: the
// same route cost both ways. Home is out of ambush range.
WorldMap twoMines(bool eastFirst) {
    WorldMap map;
    map.clear(12);
    map.placeObject({{0, 11}, ObjType::Town, "Home", 1});
    map.placeObject({{0, 0}, ObjType::Town, "Ain Sharu", 2});
    const MapObjectDef east{{4, 0}, ObjType::GoldMine, "East Mine", 0}, west{{-4, 0}, ObjType::GoldMine, "West Mine", 0};
    map.placeObject(eastFirst ? east : west);
    map.placeObject(eastFirst ? west : east);
    return map;
}

} // namespace

SUITE("Determinism — sortedCells gives (q, r) order whatever the insertion order") {
    const std::vector<HexCoord> cells = {{3, -1}, {-2, 5}, {0, 0}, {-2, -4}, {3, -7}, {1, 1}};
    const std::vector<HexCoord> want  = {{-2, -4}, {-2, 5}, {0, 0}, {1, 1}, {3, -7}, {3, -1}};
    std::unordered_set<HexCoord> forward(cells.begin(), cells.end()), backward(cells.rbegin(), cells.rend());
    CHECK(sortedCells(forward) == want);
    CHECK(sortedCells(backward) == want);
    std::unordered_map<HexCoord, int> keyed;
    for (const auto& c : cells) keyed[c] = c.q;
    CHECK(sortedCells(keyed) == want);
}

SUITE("Determinism — a seeded engine battle replays turn for turn") {
    ResourceManager rm;
    CHECK(!rm.load("data"));
    const std::string first = engineBattle(rm, 7);
    CHECK(engineBattle(rm, 7) == first);
    std::set<std::string> outcomes;
    for (uint32_t seed = 1; seed <= 6; ++seed) outcomes.insert(engineBattle(rm, seed));
    CHECK(outcomes.size() > 1);                       // the seed is what moves the dice
}

SUITE("Determinism — auto-battles draw their dice from the session seed") {
    auto a = fieldSession(1), b = fieldSession(1);
    const auto first = fights(a, 8);
    CHECK(fights(b, 8) == first);                     // same seed, same battles, in order
    CHECK(std::set<std::string>(first.begin(), first.end()).size() > 1);   // each battle has its own dice
    std::set<std::vector<std::string>> bySeed{first};
    for (uint32_t seed = 2; seed <= 5; ++seed) { auto s = fieldSession(seed); bySeed.insert(fights(s, 8)); }
    CHECK(bySeed.size() > 1);                         // another seed, another war
}

SUITE("Determinism — the auto-battle count survives save and load") {
    auto a = fieldSession(3);
    fights(a, 3);
    AdventureSession b;
    CHECK(!b.loadState(Scenario::Json::parse(a.saveState().dump())));
    CHECK_EQ(b.saveState().value("auto_battles", -1), 3);
    CHECK(fights(b, 4) == fights(a, 4));              // the loaded game fights battles 4..7 as the original does
    auto fresh = fieldSession(3);
    CHECK(fights(fresh, 3) != fights(b, 3));          // and not battles 1..3 again
}

SUITE("Determinism — the same seeded adventure steps end in the same save") {
    const std::string first = adventureDays(1);
    CHECK(first.find("battle ") != std::string::npos);   // the run includes engine battles
    CHECK(adventureDays(1) == first);
}

SUITE("Determinism — a war-band's tie between equal routes does not depend on map order") {
    for (bool eastFirst : {true, false}) {
        AdventureSession s;
        CHECK(!s.start(twoMines(eastFirst), "data"));
        for (int i = 0; i < 6 && s.owner({-4, 0}) != 2 && s.owner({4, 0}) != 2; ++i) s.endDay();
        CHECK_EQ(s.owner({-4, 0}), 2);                // the lesser (q, r) first, both times
        CHECK_EQ(s.owner({4, 0}), 0);
    }
}
