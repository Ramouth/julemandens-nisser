// test_rosters.cpp — a side's roster and a town's roster come from data: which
// buildings a town offers, what it recruits, whose treasury pays, and what a
// town keeps when it changes hands. The second roster is a fixture
// (tests/fixtures/second_roster.json) merged into a copy of data/; numbers
// come from the data.
#include "test_runner.h"
#include "adventure/AdventureSession.h"
#include <algorithm>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <set>

namespace {

using Json = Scenario::Json;
namespace fs = std::filesystem;

const HexCoord kHome{-6, 0}, kFar{6, 0}, kEastCamp{5, 0};
const int kSecondFaction = Faction::AI + 1;   // the id the first added side gets (TurnManager::addFaction)

Json readJson(const fs::path& path) {
    std::ifstream f(path);
    return Json::parse(f);
}

const Json& fixture() {
    static const Json j = readJson("tests/fixtures/second_roster.json");
    return j;
}

std::string other() { return fixture().at("roster").get<std::string>(); }

// data/ with the fixture's units and buildings added.
std::string dataDir() {
    static std::string dir;
    if (!dir.empty()) return dir;
    const fs::path out = fs::temp_directory_path() / "raids_test_rosters_data";
    fs::remove_all(out);
    fs::create_directories(out);
    for (const auto& entry : fs::directory_iterator("data"))
        if (entry.is_regular_file()) fs::copy_file(entry.path(), out / entry.path().filename());
    for (const char* key : {"units", "buildings"}) {
        const fs::path file = out / (std::string(key) + ".json");
        Json j = readJson(file);
        for (const auto& item : fixture().at(key)) j[key].push_back(item);
        std::ofstream(file) << j.dump();
    }
    return dir = out.string();
}

// Radius-8 sand map: the first side's town in the west, a town in the east
// with the given owner and roster ("kind").
WorldMap twoTowns(int farOwner = Faction::Neutral, const std::string& farKind = "") {
    WorldMap map;
    map.clear(8);
    map.placeObject({kHome, ObjType::Town, "Home",     Faction::Player});
    map.placeObject({kFar,  ObjType::Town, "Far Town", farOwner, farKind});
    return map;
}

AdventureSession started(WorldMap map) {
    AdventureSession s;
    CHECK(!s.start(std::move(map), dataDir()));
    return s;
}

AdventureSession startedFromFile(const WorldMap& map) {
    const std::string path = (fs::temp_directory_path() / "raids_test_rosters_map.json").string();
    CHECK(!map.saveJson(path));
    AdventureSession s;
    CHECK(!s.start(path, dataDir()));
    return s;
}

std::string firstRoster() { return AdventureSession::rosterFor(Faction::Player); }

// Every building standing in the town belongs to 'roster', and there is one.
bool allOf(const AdventureSession& s, const HexCoord& c, const std::string& roster) {
    const TownState* t = s.town(c);
    if (!t || t->buildings.empty()) return false;
    for (const auto& id : t->buildings) {
        const BuildingDef* b = s.resources().building(id);
        if (!b || b->faction != roster) return false;
    }
    return true;
}

// The roster's starting set, as the data lists it.
std::set<std::string> startingSet(const AdventureSession& s, const std::string& roster) {
    std::set<std::string> out;
    for (const BuildingDef* b : s.resources().buildingsFor(roster))
        if (b->starting) out.insert(b->id);
    return out;
}

// The pool holds recruits of 'roster' and of no other roster.
bool poolOnlyOf(const AdventureSession& s, const HexCoord& c, const std::string& roster) {
    const TownState* t = s.town(c);
    int own = 0;
    if (!t) return false;
    for (const auto& [id, n] : t->recruitPool) {
        const UnitType* u = s.resources().unit(id);
        if (n > 0 && (!u || u->faction != roster)) return false;
        own += n;
    }
    return own > 0;
}

// A building of the town's roster that can go up there today, "" = none.
std::string buildable(const AdventureSession& s, const HexCoord& c) {
    for (const BuildingDef* b : s.resources().buildingsFor(s.townRoster(c)))
        if (s.buildBlocker(c, b->id).empty()) return b->id;
    return "";
}

// A unit the town can hand over today, "" = none.
std::string recruitable(const AdventureSession& s, const HexCoord& c) {
    for (const UnitType* u : s.resources().unitsByTier()) {
        auto it = s.town(c)->recruitPool.find(u->id);
        if (it != s.town(c)->recruitPool.end() && it->second > 0 && s.canRecruitHere(c, u->id)) return u->id;
    }
    return "";
}

// Two sides: the second plays the fixture roster and has walked into Far Town,
// then a step off it. The first side is active again.
AdventureSession twoRosters(WorldMap map = twoTowns()) {
    auto s = started(std::move(map));
    const int east = s.addSide(kEastCamp, other());
    CHECK_EQ(east, 1);
    s.setActiveSide(east);
    s.travel(kFar);
    CHECK_EQ(s.owner(kFar), s.side(east).faction);
    s.setActiveSide(0);
    return s;
}

} // namespace

SUITE("Rosters — the first side keeps the default; a further side names its own") {
    auto s = started(twoTowns());
    CHECK_EQ(s.side(0).roster, std::string(Side::DEFAULT_ROSTER));
    CHECK_EQ(s.rosterOf(s.side(0).faction), firstRoster());
    CHECK(other() != firstRoster());
    CHECK_EQ(s.addSide(kEastCamp, "no_such_roster"), -1);     // no unit or building has it
    CHECK_EQ(s.addSide(kEastCamp, ""), -1);
    CHECK_EQ(s.sideCount(), 1);
    const int east = s.addSide(kEastCamp, other());
    CHECK_EQ(east, 1);
    CHECK_EQ(s.side(east).faction, kSecondFaction);
    CHECK_EQ(s.side(east).roster, other());
    CHECK_EQ(s.rosterOf(s.side(east).faction), other());
    CHECK_EQ(s.rosterOf(Faction::Neutral), std::string());
    const int third = s.addSide({0, 5});                      // unnamed: the default
    CHECK_EQ(s.side(third).roster, std::string(Side::DEFAULT_ROSTER));
}

SUITE("Rosters — each side's town offers its own roster's buildings and recruits") {
    auto s = twoRosters();
    const int east = 1;
    CHECK_EQ(s.townRoster(kHome), firstRoster());
    CHECK_EQ(s.townRoster(kFar), other());
    CHECK(allOf(s, kHome, firstRoster()));
    CHECK(allOf(s, kFar, other()));                 // what the first side's kind of town had is gone
    CHECK(s.town(kFar)->buildings == startingSet(s, other()));
    CHECK(poolOnlyOf(s, kHome, firstRoster()));
    CHECK(poolOnlyOf(s, kFar, other()));
    for (const UnitType* u : s.resources().unitsByTier()) {
        if (u->faction != other()) continue;
        const BuildingDef* d = s.resources().dwellingFor(u->id);
        REQUIRE(d != nullptr);
        auto it = s.town(kFar)->recruitPool.find(u->id);
        const int waiting = it == s.town(kFar)->recruitPool.end() ? 0 : it->second;
        CHECK_EQ(waiting, d->starting ? u->weeklyGrowth : 0);   // a first week's recruits, once
    }

    // The east side builds and recruits in its town, from its own treasury.
    s.setActiveSide(east);
    const BuildingDef* dwelling = nullptr;          // an unbuilt dwelling of its roster
    for (const BuildingDef* b : s.resources().buildingsFor(other()))
        if (!b->starting && !b->unlocks.empty()) dwelling = b;
    REQUIRE(dwelling != nullptr);
    const UnitType* unit = s.resources().unit(dwelling->unlocks);
    REQUIRE(unit != nullptr);
    CHECK(!s.canRecruitHere(kFar, unit->id));
    const std::string foreign = s.resources().buildingsFor(firstRoster()).front()->id;
    CHECK_EQ(s.buildBlocker(kFar, foreign), std::string("Unknown building."));
    CHECK(s.build(kFar, foreign).has_value());
    s.travel(kFar);
    REQUIRE(s.heroPos() == kFar);
    auto west = s.treasury(0).amounts;
    ResourcePool before = s.treasury(east);
    CHECK(!s.build(kFar, dwelling->id));
    before -= dwelling->cost;
    CHECK(s.treasury(east).amounts == before.amounts);
    CHECK(s.treasury(0).amounts == west);
    CHECK(s.canRecruitHere(kFar, unit->id));
    CHECK(!s.recruit(kFar, unit->id, 1));
    before -= unit->cost;
    CHECK(s.treasury(east).amounts == before.amounts);
    CHECK(s.treasury(0).amounts == west);
    CHECK_EQ(s.army(east).size(), (size_t)1);

    // A building no effect hangs on (a hall for champions) is a building like any other.
    const BuildingDef* hall = nullptr;
    for (const BuildingDef* b : s.resources().buildingsFor(other()))
        if (b->income == 0 && b->unlocks.empty() && !b->starting) hall = b;
    REQUIRE(hall != nullptr);
    CHECK(s.buildBlocker(kFar, hall->id).rfind("Tomorrow", 0) == 0);   // known here: only the one-a-day rule stops it

    // The first side likewise, in its own.
    s.setActiveSide(0);
    const std::string mine = buildable(s, kHome);
    REQUIRE(!mine.empty());
    const std::string theirs = dwelling->id;
    CHECK_EQ(s.buildBlocker(kHome, s.resources().buildingsFor(other()).back()->id), std::string("Unknown building."));
    const auto eastBefore = s.treasury(east).amounts;
    ResourcePool mineBefore = s.treasury(0);
    CHECK(!s.build(kHome, mine));
    mineBefore -= s.resources().building(mine)->cost;
    const std::string recruit = recruitable(s, kHome);
    REQUIRE(!recruit.empty());
    CHECK_EQ(s.resources().unit(recruit)->faction, firstRoster());
    s.setArmy({});
    CHECK(!s.recruit(kHome, recruit, 1));
    mineBefore -= s.resources().unit(recruit)->cost;
    CHECK(s.treasury(0).amounts == mineBefore.amounts);
    CHECK(s.treasury(east).amounts == eastBefore);
    CHECK(theirs != mine);
}

SUITE("Rosters — income and the month's bonus reach both sides") {
    auto s = twoRosters();
    const int east = 1;
    s.setActiveSide(east);                          // no company, no wages: only income moves the gold
    const int eastFaction = s.side(east).faction;
    // The east town's hall pays more than a bare town, and that reaches it though it is not active.
    CHECK(s.townGold(kFar) > s.resources().mineIncome(ObjType::Town)[Resource::Gold]);
    CHECK_EQ(s.dailyIncome(eastFaction)[Resource::Gold], s.townGold(kFar));
    CHECK_EQ(s.dailyIncome()[Resource::Gold], s.dailyIncome(eastFaction)[Resource::Gold]);   // unnamed: the active side's
    CHECK(s.dailyIncome(s.side(0).faction)[Resource::Gold] > 0);
    {
        s.setActiveSide(0);                         // the first side ends the day: the east hall still pays the east
        const int had = s.treasury(east)[Resource::Gold];
        s.endDay();
        CHECK_EQ(s.treasury(east)[Resource::Gold], had + s.townGold(kFar));
        s.setActiveSide(east);
    }
    int bonus[2] = {0, 0};
    bool paid = true;
    std::string event;
    while (s.day() < 28) {
        const int expect[2] = {s.dailyIncome(s.side(0).faction)[Resource::Gold], s.dailyIncome(eastFaction)[Resource::Gold]};
        const int had[2] = {s.treasury(0)[Resource::Gold], s.treasury(east)[Resource::Gold]};
        event = s.endDay();
        for (int i = 0; i < 2; ++i) {
            const int extra = s.treasury(i)[Resource::Gold] - had[i] - expect[i];
            paid &= extra >= 0;
            bonus[i] += extra;
        }
    }
    CHECK(paid);
    CHECK_EQ(s.day(), 28);
    CHECK(bonus[0] > 0);                            // the first month's event pays
    CHECK_EQ(bonus[1], bonus[0]);
    CHECK(event.find(std::to_string(bonus[0])) != std::string::npos);
}

SUITE("Rosters — a town keeps the roster of the first side to hold it") {
    auto s = twoRosters();
    const int east = 1;
    CHECK_EQ(s.town(kFar)->roster, other());
    CHECK_EQ(s.town(kHome)->roster, firstRoster());
    s.setActiveSide(east);
    s.travel({7, 2});                               // out of the way
    s.setActiveSide(0);
    const auto built = s.town(kFar)->buildings;
    const auto pool = s.town(kFar)->recruitPool;
    for (int tries = 0; tries < 4 && s.owner(kFar) != s.side(0).faction; ++tries) {
        s.travel(kFar);
        if (s.owner(kFar) != s.side(0).faction) s.endDay();
    }
    REQUIRE(s.owner(kFar) == s.side(0).faction);
    REQUIRE(s.heroPos() == kFar);
    CHECK_EQ(s.townRoster(kFar), other());
    CHECK(s.town(kFar)->buildings == built);        // nothing of the first side's roster went up
    for (const auto& [id, n] : pool) CHECK(s.town(kFar)->recruitPool.at(id) >= n);   // not emptied
    CHECK(poolOnlyOf(s, kFar, other()));

    // The new holder builds and recruits the town's roster, from its own treasury.
    const std::string next = buildable(s, kFar);
    REQUIRE(!next.empty());
    CHECK_EQ(s.resources().building(next)->faction, other());
    CHECK_EQ(s.buildBlocker(kFar, s.resources().buildingsFor(firstRoster()).back()->id), std::string("Unknown building."));
    const auto eastBefore = s.treasury(east).amounts;
    ResourcePool mine = s.treasury(0);
    CHECK(!s.build(kFar, next));
    mine -= s.resources().building(next)->cost;
    const std::string unit = recruitable(s, kFar);
    REQUIRE(!unit.empty());
    CHECK_EQ(s.resources().unit(unit)->faction, other());
    s.setArmy({});
    CHECK(!s.recruit(kFar, unit, 1));
    mine -= s.resources().unit(unit)->cost;
    CHECK(s.treasury(0).amounts == mine.amounts);
    CHECK(s.treasury(east).amounts == eastBefore);

    // And its own town, taken by the east side, stays the first roster's.
    s.setActiveSide(east);
    for (int tries = 0; tries < 6 && s.owner(kHome) != s.side(east).faction; ++tries) {
        s.travel(kHome);
        if (s.owner(kHome) != s.side(east).faction) s.endDay();
    }
    REQUIRE(s.owner(kHome) == s.side(east).faction);
    CHECK_EQ(s.townRoster(kHome), firstRoster());
    CHECK(allOf(s, kHome, firstRoster()));
}

SUITE("Rosters — with one side a town follows its owner, as it always has") {
    auto s = startedFromFile(twoTowns());
    CHECK_EQ(s.townRoster(kFar), std::string());               // unheld, and the map names no roster
    CHECK(s.town(kFar)->buildings == startingSet(s, firstRoster()));
    CHECK(s.town(kFar)->recruitPool.empty());
    for (int tries = 0; tries < 4 && s.owner(kFar) != s.side(0).faction; ++tries) {
        s.travel(kFar);
        if (s.owner(kFar) != s.side(0).faction) s.endDay();
    }
    REQUIRE(s.owner(kFar) == s.side(0).faction);
    CHECK_EQ(s.townRoster(kFar), firstRoster());
    CHECK(s.town(kFar)->roster.empty());                         // by its owner, not settled
    CHECK(s.town(kHome)->roster.empty());

    // The save has none of the roster keys.
    const Json save = s.saveState();
    REQUIRE(!save.is_null());
    CHECK(!save.contains("roster"));
    CHECK(!save.contains("sides"));
    for (const auto& town : save.at("towns")) CHECK(!town.contains("roster"));
    AdventureSession b;
    CHECK(!b.loadState(Json::parse(save.dump())));
    CHECK_EQ(b.side(0).roster, std::string(Side::DEFAULT_ROSTER));
    CHECK_EQ(b.townRoster(kFar), firstRoster());
    CHECK(b.town(kFar)->roster.empty());
}

SUITE("Rosters — the map names a town's roster (\"kind\"), whoever holds it") {
    // Through the map file: the key is read and written.
    const std::string path = (fs::temp_directory_path() / "raids_test_rosters_kind.json").string();
    CHECK(!twoTowns(Faction::Neutral, other()).saveJson(path));
    {
        WorldMap read;
        CHECK(!read.loadJson(path));
        REQUIRE(read.objectAt(kFar) != nullptr);
        CHECK_EQ(read.objectAt(kFar)->kind, other());
        CHECK(read.objectAt(kHome)->kind.empty());
    }
    Json file = readJson(path);
    bool keyed = false;
    for (const auto& o : file.at("objects")) keyed |= o.value("name", "") == "Far Town" && o.value("kind", "") == other();
    CHECK(keyed);

    AdventureSession s;
    CHECK(!s.start(path, dataDir()));
    CHECK_EQ(s.sideCount(), 1);
    CHECK_EQ(s.owner(kFar), (int)Faction::Neutral);
    CHECK_EQ(s.townRoster(kFar), other());
    CHECK(s.town(kFar)->buildings == startingSet(s, other()));
    CHECK(poolOnlyOf(s, kFar, other()));
    CHECK_EQ(s.townRoster(kHome), firstRoster());              // no key: as before
    CHECK(s.town(kHome)->buildings == startingSet(s, firstRoster()));

    // Taken by the one side there is, of another roster: still the map's.
    for (int tries = 0; tries < 4 && s.owner(kFar) != s.side(0).faction; ++tries) {
        s.travel(kFar);
        if (s.owner(kFar) != s.side(0).faction) s.endDay();
    }
    REQUIRE(s.owner(kFar) == s.side(0).faction);
    CHECK_EQ(s.townRoster(kFar), other());
    CHECK(allOf(s, kFar, other()));
    const std::string next = buildable(s, kFar);
    REQUIRE(!next.empty());
    CHECK_EQ(s.resources().building(next)->faction, other());
    CHECK(s.town(kFar)->roster.empty());                         // the map says it; nothing to save
    for (const auto& town : s.saveState().at("towns")) CHECK(!town.contains("roster"));

    // A roster no unit or building has is a map error, named.
    AdventureSession bad;
    const auto err = bad.start(twoTowns(Faction::Neutral, "no_such_roster"), dataDir());
    REQUIRE(err.has_value());
    CHECK(err->find("no_such_roster") != std::string::npos);
    CHECK(err->find("Far Town") != std::string::npos);
}

SUITE("Rosters — a town the map gives a further side wakes when that side arrives") {
    // No roster on the map: bare until its side exists, then that side's.
    auto s = started(twoTowns(kSecondFaction));
    CHECK(s.town(kFar)->buildings.empty());
    CHECK(s.town(kFar)->recruitPool.empty());
    const int east = s.addSide(kEastCamp, other());
    REQUIRE(east == 1);
    REQUIRE(s.side(east).faction == kSecondFaction);
    CHECK_EQ(s.townRoster(kFar), other());
    CHECK(s.town(kFar)->buildings == startingSet(s, other()));
    CHECK(poolOnlyOf(s, kFar, other()));
    const auto once = s.town(kFar)->recruitPool;

    // Named on the map: it had its buildings and recruits from the start, and gets them once.
    auto named = started(twoTowns(kSecondFaction, other()));
    CHECK(named.town(kFar)->recruitPool == once);
    CHECK_EQ(named.addSide(kEastCamp, firstRoster()), 1);       // even held by a side of another roster
    CHECK_EQ(named.townRoster(kFar), other());
    CHECK(named.town(kFar)->recruitPool == once);
    CHECK(named.town(kFar)->buildings == startingSet(named, other()));
}

SUITE("Save — rosters round-trip: each side's, and the towns they settled") {
    auto a = startedFromFile(twoTowns());
    const int east = a.addSide(kEastCamp, other());
    a.setActiveSide(east);
    a.travel(kFar);
    a.travel({7, 2});
    a.setActiveSide(0);
    for (int tries = 0; tries < 4 && a.owner(kFar) != a.side(0).faction; ++tries) {
        a.travel(kFar);
        if (a.owner(kFar) != a.side(0).faction) a.endDay();
    }
    REQUIRE(a.owner(kFar) == a.side(0).faction);                 // held by the first side, of the other roster
    const Json save = a.saveState();
    REQUIRE(!save.is_null());
    CHECK(!save.contains("roster"));                             // the first side's is the default
    CHECK_EQ(save.at("sides").at(0).at("roster").get<std::string>(), other());

    AdventureSession b;
    CHECK(!b.loadState(Json::parse(save.dump())));
    REQUIRE(b.sideCount() == 2);
    for (int i = 0; i < 2; ++i) CHECK_EQ(b.side(i).roster, a.side(i).roster);
    CHECK_EQ(b.side(east).roster, other());
    for (const HexCoord& c : {kHome, kFar}) {
        CHECK_EQ(b.townRoster(c), a.townRoster(c));
        CHECK_EQ(b.town(c)->roster, a.town(c)->roster);
        CHECK(b.town(c)->buildings == a.town(c)->buildings);
        CHECK(b.town(c)->recruitPool == a.town(c)->recruitPool);
    }
    CHECK_EQ(b.townRoster(kFar), other());
    CHECK_EQ(b.townRoster(kHome), firstRoster());
    CHECK_EQ(buildable(b, kFar), buildable(a, kFar));
}
