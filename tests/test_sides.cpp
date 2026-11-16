// test_sides.cpp — AdventureSession's sides: one Side per player, an active
// index, and the player accessors forwarding to the active side. Uses the real
// data/ registry; numbers come from the data.
#include "test_runner.h"
#include "adventure/AdventureSession.h"
#include <algorithm>
#include <filesystem>
#include <iostream>

namespace {

using Json = Scenario::Json;

const HexCoord kHome{-6, 0}, kFar{6, 0}, kWestMine{-3, 0}, kEastMine{3, 0};

// Radius-8 sand map, the same from either end: a town and a gold mine each.
// The west town is the first side's; everything else is neutral.
WorldMap twoEndsMap() {
    WorldMap map;
    map.clear(8);
    map.placeObject({kHome,     ObjType::Town,     "Home",      Faction::Player});
    map.placeObject({kWestMine, ObjType::GoldMine, "West Mine", Faction::Neutral});
    map.placeObject({kEastMine, ObjType::GoldMine, "East Mine", Faction::Neutral});
    map.placeObject({kFar,      ObjType::Town,     "Far Town",  Faction::Neutral});
    return map;
}

AdventureSession started() {
    AdventureSession s;
    CHECK(!s.start(twoEndsMap(), "data"));
    return s;
}

// The same map from a file, so the session can be saved.
AdventureSession startedFromFile() {
    const std::string path = (std::filesystem::temp_directory_path() / "raids_test_sides_map.json").string();
    CHECK(!twoEndsMap().saveJson(path));
    AdventureSession s;
    CHECK(!s.start(path, "data"));
    return s;
}

// Two troop kinds of the first side's roster, from units.json.
std::vector<std::string> rosterUnits(const AdventureSession& s) {
    std::vector<std::string> ids;
    for (const UnitType* u : s.resources().unitsByTier())
        if (u->faction == AdventureSession::rosterFor(Faction::Player) && ids.size() < 2) ids.push_back(u->id);
    return ids;
}

std::vector<HexCoord> sorted(const std::unordered_set<HexCoord>& cells) {
    std::vector<HexCoord> out(cells.begin(), cells.end());
    std::sort(out.begin(), out.end(), [](const HexCoord& a, const HexCoord& b) {
        return a.q != b.q ? a.q < b.q : a.r < b.r;
    });
    return out;
}

// A save with its unordered lists (hash-set order) sorted, to compare two saves.
Json normalized(Json save) {
    for (const char* key : {"explored", "control", "towns", "encounters", "encounter_armies", "finds", "ruled_out",
                            "garrisons", "pickups", "site_weeks", "visited_once", "opened", "items"})
        if (save.contains(key)) std::sort(save[key].begin(), save[key].end());
    if (save.contains("sides"))
        for (auto& side : save["sides"]) side = normalized(side);
    return save;
}

bool sameArmy(const std::vector<AdventureSession::Stack>& a, const std::vector<AdventureSession::Stack>& b) {
    if (a.size() != b.size()) return false;
    for (size_t i = 0; i < a.size(); ++i)
        if (a[i].id != b[i].id || a[i].count != b[i].count) return false;
    return true;
}

} // namespace

SUITE("Sides — a started session has one side, and the accessors are its") {
    auto s = started();
    CHECK_EQ(s.sideCount(), 1);
    CHECK_EQ(s.activeSide(), 0);
    CHECK_EQ(s.side(0).faction, (int)Faction::Player);
    CHECK(s.side(0).hero.pos == s.heroPos());
    CHECK(s.heroPos() == kHome);
    CHECK(s.side(0).moves == s.moves());
    CHECK(s.side(0).explored == s.explored());
    CHECK_EQ(s.side(0).specials.size(), s.specials().size());
    CHECK(s.treasury(0).amounts == s.treasury().amounts);
    CHECK(sameArmy(s.army(0), s.army()));
    CHECK_EQ(s.sideOf(Faction::Player), 0);
    CHECK_EQ(s.sideOf(Faction::AI), -1);          // war-bands are not a side
    CHECK(!s.setActiveSide(1));
    CHECK(!s.setActiveSide(-1));
    CHECK_EQ(s.activeSide(), 0);
}

SUITE("Sides — a second side starts with its own hero, treasury and fog") {
    auto s = started();
    const auto firstTreasury = s.treasury().amounts;
    const auto firstExplored = s.explored();
    const float firstMoves = s.moves();
    const size_t company = s.specials().size();

    CHECK_EQ(s.addSide({99, 99}), -1);            // off the map
    CHECK_EQ(s.sideCount(), 1);
    const int east = s.addSide({5, 0});
    CHECK_EQ(east, 1);
    CHECK_EQ(s.sideCount(), 2);
    CHECK_EQ(s.activeSide(), 0);                  // adding a side does not hand it the turn
    CHECK(s.side(east).faction != s.side(0).faction);
    CHECK(s.side(east).faction != (int)Faction::Neutral);
    CHECK(s.side(east).faction != (int)Faction::AI);
    CHECK_EQ(s.sideOf(s.side(east).faction), east);
    CHECK(s.side(east).hero.pos == HexCoord(5, 0));
    CHECK_EQ(s.treasury(east)[Resource::Gold], AdventureSession::STARTING_GOLD);
    CHECK(s.side(east).specials.empty());         // the first side's companions are its own
    CHECK(s.army(east).empty());

    // It sees its own end of the map and not the other; the first side likewise.
    CHECK(s.side(east).explored.count({8, 0}) == 1);
    CHECK(s.side(east).explored.count(kHome) == 0);
    CHECK(s.side(0).explored.count({8, 0}) == 0);

    // Nothing of the first side moved.
    CHECK(s.heroPos() == kHome);
    CHECK(s.treasury().amounts == firstTreasury);
    CHECK(s.explored() == firstExplored);
    CHECK(s.moves() == firstMoves);
    CHECK_EQ(s.specials().size(), company);
}

SUITE("Sides — the active side acts; the other side's state stays as it was") {
    auto s = started();
    const auto units = rosterUnits(s);
    CHECK_EQ((int)units.size(), 2);
    if (units.size() < 2) return;
    const int east = s.addSide({5, 0});
    s.setArmy({{units[0], 7}});
    const auto westArmy = s.army();
    const auto westTreasury = s.treasury().amounts;
    const auto westExplored = s.explored();
    const float westMoves = s.moves();

    CHECK(s.setActiveSide(east));
    CHECK_EQ(s.activeSide(), east);
    CHECK(s.heroPos() == HexCoord(5, 0));         // the forwarding accessors now mean the east side
    CHECK(s.specials().empty());
    CHECK(s.army().empty());

    // Army.
    s.setArmy({{units[1], 3}});
    CHECK(sameArmy(s.army(), {{units[1], 3}}));
    CHECK(sameArmy(s.army(0), westArmy));

    // Hero position, movement points, owned sites.
    const float before = s.moves();
    CHECK_EQ((int)s.travel(kFar).size(), 1);
    CHECK(s.heroPos() == kFar);
    CHECK(s.moves() < before);
    CHECK_EQ(s.owner(kFar), s.side(east).faction);
    CHECK_EQ(s.owner(kHome), s.side(0).faction);
    s.travel(kEastMine);
    CHECK_EQ(s.owner(kEastMine), s.side(east).faction);
    CHECK_EQ(s.minesHeld(s.side(east).faction), 1);
    CHECK_EQ(s.minesHeld(s.side(0).faction), 0);
    CHECK(s.side(0).hero.pos == kHome);
    CHECK(s.side(0).moves == westMoves);

    // Resources.
    ResourcePool gift;
    gift[Resource::Wood] = 4;
    const int wood = s.treasury()[Resource::Wood];
    s.give(gift);
    CHECK_EQ(s.treasury()[Resource::Wood], wood + 4);
    CHECK_EQ(s.treasury(east)[Resource::Wood], wood + 4);
    CHECK(s.treasury(0).amounts == westTreasury);
    CHECK(s.dailyIncome(s.side(east).faction)[Resource::Gold] > 0);     // its town and mine pay it
    CHECK_EQ(s.dailyIncome(s.side(east).faction)[Resource::Gold],
             s.townGold(kFar) + s.resources().mineIncome(ObjType::GoldMine)[Resource::Gold]);

    // Explored cells: the east side's walk showed the first side nothing.
    CHECK(s.side(0).explored == westExplored);
    CHECK(s.explored() == s.side(east).explored);
    CHECK(s.explored() != westExplored);

    // A town answers to the side that holds it, whoever is active.
    const std::string asHolder = s.buildBlocker(kFar, "no_such_building");
    CHECK(s.setActiveSide(0));
    CHECK(s.heroPos() == kHome);
    CHECK(sameArmy(s.army(), westArmy));
    CHECK(s.treasury().amounts == westTreasury);
    CHECK(s.explored() == westExplored);
    CHECK(s.buildBlocker(kFar, "no_such_building") != asHolder);
    CHECK(s.recruit(kFar, units[0], 1).has_value());

    // The first side takes the west mine: its own, not the east side's.
    s.travel(kWestMine);
    CHECK_EQ(s.owner(kWestMine), s.side(0).faction);
    CHECK_EQ(s.minesHeld(s.side(0).faction), 1);
    CHECK_EQ(s.minesHeld(s.side(east).faction), 1);
    CHECK(s.side(east).hero.pos == kEastMine);
}

SUITE("Sides — starting again leaves one side") {
    auto s = started();
    s.addSide({5, 0});
    s.setActiveSide(1);
    CHECK(!s.start(twoEndsMap(), "data"));
    CHECK_EQ(s.sideCount(), 1);
    CHECK_EQ(s.activeSide(), 0);
    CHECK(s.heroPos() == kHome);
    CHECK_EQ(s.addSide({5, 0}), 1);
    CHECK_EQ(s.treasury(1)[Resource::Gold], AdventureSession::STARTING_GOLD);
}

SUITE("Save — one side saves in the layout saves always had") {
    auto s = startedFromFile();
    s.travel(kWestMine);
    const Json save = s.saveState();
    CHECK(!save.is_null());
    CHECK(!save.contains("sides"));
    CHECK(!save.contains("active_side"));
    CHECK(!save.contains("faction"));
    // The first side's state sits at the top level, where older saves have it.
    for (const char* key : {"hero", "moves", "army", "treasury", "explored", "items", "equipped", "specials",
                            "departed_specials", "hero_progress", "path", "learned", "fieldwork_stock",
                            "visited_once", "stables_week"})
        CHECK(save.contains(key));
    CHECK(save.at("level_cap").contains("cap"));
    CHECK(save.at("level_cap").contains("reached_day"));
    CHECK(save.at("level_cap").contains("xp_lost"));

    AdventureSession b;
    CHECK(!b.loadState(Json::parse(save.dump())));
    CHECK_EQ(b.sideCount(), 1);
    CHECK(b.heroPos() == s.heroPos());
    {
        const Json again = normalized(b.saveState()), first = normalized(save);
        for (const auto& [key, value] : first.items())
            if (!again.contains(key) || again.at(key) != value) std::cerr << "save differs at " << key << "\n";
        CHECK(again == first);
    }
}

SUITE("Save — two sides round-trip, each with its own state") {
    auto a = startedFromFile();
    const auto units = rosterUnits(a);
    CHECK_EQ((int)units.size(), 2);
    if (units.size() < 2) return;
    a.setArmy({{units[0], 7}});
    a.travel(kWestMine);
    const int east = a.addSide({5, 0});
    a.setActiveSide(east);
    a.setArmy({{units[1], 3}});
    a.travel(kFar);
    ResourcePool gift;
    gift[Resource::Crystal] = 9;
    a.give(gift);
    const Json save = a.saveState();
    CHECK(!save.is_null());
    CHECK_EQ((int)save.at("sides").size(), 1);
    CHECK_EQ(save.at("active_side").get<int>(), east);

    AdventureSession b;
    CHECK(!b.loadState(Json::parse(save.dump())));
    CHECK_EQ(b.sideCount(), 2);
    CHECK_EQ(b.activeSide(), east);
    for (int i = 0; i < 2; ++i) {
        CHECK_EQ(b.side(i).faction, a.side(i).faction);
        CHECK(b.side(i).hero.pos == a.side(i).hero.pos);
        CHECK(b.side(i).moves == a.side(i).moves);
        CHECK(b.side(i).movesMax == a.side(i).movesMax);
        CHECK(b.treasury(i).amounts == a.treasury(i).amounts);
        CHECK(sameArmy(b.army(i), a.army(i)));
        CHECK(sorted(b.side(i).explored) == sorted(a.side(i).explored));
        CHECK(sorted(b.side(i).visible) == sorted(a.side(i).visible));
        CHECK_EQ(b.side(i).specials.size(), a.side(i).specials.size());
    }
    CHECK(b.side(0).hero.pos != b.side(east).hero.pos);
    CHECK(b.treasury(0).amounts != b.treasury(east).amounts);
    CHECK(!sameArmy(b.army(0), b.army(east)));
    CHECK(b.side(0).explored != b.side(east).explored);
    CHECK_EQ(b.owner(kFar), b.side(east).faction);
    CHECK_EQ(b.owner(kWestMine), b.side(0).faction);
    CHECK(b.heroPos() == kFar);                   // the east side is still the active one
    {
        const Json again = normalized(b.saveState()), first = normalized(save);
        for (const auto& [key, value] : first.items())
            if (!again.contains(key) || again.at(key) != value) std::cerr << "save differs at " << key << "\n";
        CHECK(again == first);
    }

    // A save whose active side does not exist is damaged, not silently side 0.
    Json bad = save;
    bad["active_side"] = 5;
    AdventureSession c;
    CHECK(c.loadState(bad).has_value());
    CHECK(!c.started());
}
