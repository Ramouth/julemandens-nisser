// test_ambush.cpp — a hidden guard (encounters "hidden": true): unseen on the map
// and in the story's sightings, no zone of control, until the hero steps on its
// cell; then the fight is pending as an ambush. And the "near" trigger that warns
// of it first.
#include "test_runner.h"
#include "adventure/AdventureSession.h"
#include <filesystem>
#include <fstream>

namespace {

namespace fs = std::filesystem;
using Json = nlohmann::json;

std::string tmp(const std::string& name) { return (fs::temp_directory_path() / name).string(); }

// Grass; the hero at (-4, 0) beside its town; grimlings hidden at (0, 0) on the
// road east, a church beyond them at (4, 0).
std::string glade() {
    WorldMap map;
    map.clear(6);
    for (const auto& [c, t] : map) map.setTile(c, makeTile(Terrain::Grass));
    map.placeObject({{-5, 0}, ObjType::Town, "Home", 1, ""});
    map.placeObject({{0, 0}, ObjType::Guard, "Grimlinger", 0, ""});
    map.placeObject({{4, 0}, ObjType::QuestGiver, "Kirken", 0, ""});
    map.setStart(HexCoord{-4, 0});
    const std::string path = tmp("umm_ambush_map.json");
    CHECK(!map.saveJson(path));
    return path;
}

std::string encounters(bool hidden = true) {
    const std::string path = tmp("umm_ambush.encounters.json");
    Json grim = {{"guards", {{{"id", "grey_wolf"}, {"count", 2}}}}, {"reward", {{"Gold", 100}}}, {"layout", "corridor_ambush"}};
    if (hidden) grim["hidden"] = true;
    std::ofstream(path) << Json{{"objects", {{"Grimlinger", grim}}}}.dump();
    return path;
}

// The warning at `within` hexes (ending the move unless stop is false), the
// grimlings' cry at the engage, and a sighting that must never fire.
std::string triggers(int within, bool stop = true) {
    const std::string path = tmp("umm_ambush.triggers.json");
    Json warnWhen = {{"event", "near"}, {"name", "Grimlinger"}, {"within", within}};
    if (!stop) warnWhen["stop"] = false;
    std::ofstream(path) << Json{{"start_companions", Json::array()}, {"triggers", {
        {{"id", "warn"}, {"when", warnWhen},
         {"do", {{{"say", Json::array({Json::array({"Nisse", "Pas på, det knager i skoven!"})})}}}}},
        {{"id", "cry"}, {"when", {{"event", "engage"}, {"name", "Grimlinger"}}},
         {"do", {{{"say", Json::array({Json::array({"Grimling", "Bøh!"})})}}}}},
        {{"id", "seen"}, {"when", {{"event", "see"}, {"name", "Grimlinger"}}},
         {"do", {{{"flag", {{"grim_seen", true}}}}}}},
        {{"id", "won"}, {"when", {{"event", "encounter_won"}, {"name", "Grimlinger"}}},
         {"do", {{{"flag", {{"grim_beaten", true}}}}}}}}}}.dump();
    return path;
}

std::vector<std::string> said(AdventureSession& s) {
    std::vector<std::string> out;
    for (const auto& e : s.scenario().drainStory())
        if (e.value("kind", "") == "line") out.push_back(e.value("text", ""));
    return out;
}

} // namespace

SUITE("Ambush — a hidden guard is no encounter: no zone, no sighting, no detour") {
    AdventureSession s;
    REQUIRE(!s.start(glade(), "data", encounters(), 1, triggers(2)));
    s.setArmy({{"levy_spearman", 30}});
    const HexCoord grim{0, 0};
    CHECK(s.hiddenGuardAt(grim));
    CHECK(!s.isEncounter(grim));
    CHECK(s.encounterAt(grim) != nullptr);                 // the fight is there all the same
    for (int d = 0; d < 6; ++d) CHECK(!s.guardZoneAt(grim.neighbor(d)).has_value());
    CHECK(s.isExplored(grim));                             // in sight from the start ...
    CHECK(!s.flags().contains("grim_seen"));               // ... and still not seen
    // The route east goes straight through it, as through open ground.
    const auto way = s.route({4, 0});
    CHECK(std::find(way.begin(), way.end(), grim) != way.end());
    CHECK_EQ(static_cast<int>(way.size()), 8);

    // A visible guard there would be a detour and a zone of control.
    AdventureSession plain;
    REQUIRE(!plain.start(glade(), "data", encounters(false), 1, triggers(2)));
    CHECK(plain.isEncounter(grim) && !plain.hiddenGuardAt(grim));
    CHECK(plain.guardZoneAt({-1, 0}) == grim);
}

SUITE("Ambush — a long move past the warning stops at it; the next move springs the ambush with its own layout") {
    AdventureSession s;
    REQUIRE(!s.start(glade(), "data", encounters(), 1, triggers(2)));
    s.setArmy({{"levy_spearman", 30}});
    said(s);
    auto steps = s.travel({4, 0});                         // clicked far past them
    CHECK_EQ(static_cast<int>(steps.size()), 2);           // (-3,0) (-2,0): the warning ends the move
    CHECK(s.heroPos() == HexCoord(-2, 0));
    CHECK(!s.pendingEncounter().has_value());
    auto lines = said(s);
    CHECK(lines.size() == 1 && lines[0] == "Pas på, det knager i skoven!");

    steps = s.travel({4, 0});                              // the player walks on regardless
    CHECK_EQ(static_cast<int>(steps.size()), 1);           // (-1,0): stopped as it steps in
    CHECK(s.heroPos() == HexCoord(-1, 0));
    REQUIRE(s.pendingEncounter().has_value());
    CHECK(*s.pendingEncounter() == HexCoord(0, 0));
    CHECK(s.pendingIsAmbush());
    REQUIRE(s.encounterAt({0, 0}) != nullptr);
    CHECK(s.encounterAt({0, 0})->layout == "corridor_ambush");
    CHECK(s.encounterAt({0, 0})->guardsJson.find("grey_wolf") != std::string::npos);
    lines = said(s);
    CHECK(lines.size() == 1 && lines[0] == "Bøh!");
    CHECK(!s.flags().contains("grim_seen"));

    // Retreat: they stay, still hidden; the hero beside them. Stepping in again springs them again,
    // and neither the warning nor the cry, each fired once, is said twice.
    s.resolveEncounter(false);
    CHECK(!s.pendingEncounter().has_value());
    CHECK(s.hiddenGuardAt({0, 0}) && !s.isEncounter({0, 0}));
    CHECK(s.heroPos() == HexCoord(-1, 0));
    s.travel({4, 0});
    REQUIRE(s.pendingEncounter().has_value());
    CHECK(s.pendingIsAmbush());
    CHECK(said(s).empty());                                // both lines fired once, like any trigger

    // Saved and loaded with them still hidden.
    s.resolveEncounter(false);
    const Json save = s.saveState();
    AdventureSession loaded;
    REQUIRE(!loaded.start(glade(), "data", encounters(), 1, triggers(2)));
    CHECK(!loaded.loadState(save));
    CHECK(loaded.hiddenGuardAt({0, 0}) && !loaded.isEncounter({0, 0}));
    CHECK(loaded.heroPos() == HexCoord(-1, 0));

    // Won: they are gone, the reward is paid, the hero stands where they hid.
    loaded.endDay();
    loaded.travel({4, 0});
    REQUIRE(loaded.pendingEncounter().has_value() && loaded.pendingIsAmbush());
    const int gold = loaded.treasury()[Resource::Gold];
    loaded.resolveEncounter(true);
    CHECK(!loaded.hiddenGuardAt({0, 0}) && !loaded.isEncounter({0, 0}) && loaded.encounterAt({0, 0}) == nullptr);
    CHECK(loaded.flags().value("grim_beaten", false));
    CHECK_EQ(loaded.treasury()[Resource::Gold], gold + 100);
    CHECK(loaded.heroPos() == HexCoord(0, 0));
    CHECK(!loaded.pendingIsAmbush());
    const Json after = loaded.saveState();
    AdventureSession reloaded;
    REQUIRE(!reloaded.start(glade(), "data", encounters(), 1, triggers(2)));
    CHECK(!reloaded.loadState(after));
    CHECK(!reloaded.hiddenGuardAt({0, 0}) && reloaded.encounterAt({0, 0}) == nullptr);   // beaten stays beaten
}

SUITE("Ambush — a warning with \"stop\": false lets the move go on into the ambush") {
    AdventureSession s;
    REQUIRE(!s.start(glade(), "data", encounters(), 1, triggers(2, false)));
    s.setArmy({{"levy_spearman", 30}});
    said(s);
    const auto steps = s.travel({4, 0});
    CHECK_EQ(static_cast<int>(steps.size()), 3);           // past the warning at (-2,0), to (-1,0)
    CHECK(s.heroPos() == HexCoord(-1, 0));
    REQUIRE(s.pendingEncounter().has_value());
    CHECK(s.pendingIsAmbush());
    const auto lines = said(s);
    REQUIRE(lines.size() == 2);
    CHECK(lines[0] == "Pas på, det knager i skoven!");
    CHECK(lines[1] == "Bøh!");

    // "stop" must be true or false.
    const std::string path = tmp("umm_ambush_stop.triggers.json");
    std::ofstream(path) << R"({"triggers": [{"id": "w", "when": {"event": "near", "name": "Grimlinger", "within": 2, "stop": "no"},
        "do": [{"say": [["Nisse", "Hm."]]}]}]})";
    AdventureSession bad;
    CHECK(bad.start(glade(), "data", encounters(), 1, path).has_value());
}

SUITE("Ambush — a near trigger that says nothing does not stop the move") {
    const std::string path = tmp("umm_ambush_quiet.triggers.json");
    std::ofstream(path) << R"({"triggers": [{"id": "w", "when": {"event": "near", "name": "Grimlinger", "within": 2},
        "do": [{"flag": {"grim_near": true}}]}]})";
    AdventureSession s;
    REQUIRE(!s.start(glade(), "data", encounters(), 1, path));
    s.setArmy({{"levy_spearman", 30}});
    s.travel({4, 0});
    CHECK(s.flags().value("grim_near", false));
    CHECK(s.heroPos() == HexCoord(-1, 0) && s.pendingEncounter().has_value());
}

SUITE("Ambush — one step into both the warning and the ambush: the warning first") {
    AdventureSession s;
    REQUIRE(!s.start(glade(), "data", encounters(), 1, triggers(0)));   // within 0: only on its cell
    s.setArmy({{"levy_spearman", 30}});
    said(s);
    s.travel({4, 0});
    REQUIRE(s.pendingEncounter().has_value());
    const auto lines = said(s);
    REQUIRE(lines.size() == 2);
    CHECK(lines[0] == "Pas på, det knager i skoven!");
    CHECK(lines[1] == "Bøh!");
}

SUITE("Ambush — a near trigger fires once, at the step that comes within reach") {
    AdventureSession s;
    REQUIRE(!s.start(glade(), "data", encounters(), 1, triggers(2)));
    s.setArmy({{"levy_spearman", 30}});
    said(s);
    s.travel({-3, 0});                                     // three hexes off: not yet
    CHECK(said(s).empty());
    CHECK(!s.scenario().fired("warn"));
    s.travel({-2, 0});                                     // two: the warning
    const auto lines = said(s);
    CHECK(lines.size() == 1 && lines[0] == "Pas på, det knager i skoven!");
    CHECK(!s.pendingEncounter().has_value());
    s.travel({-1, 0});                                     // closer still: once is enough
    CHECK(said(s).empty());
    s.travel({-2, 0});
    s.travel({-1, 0});
    CHECK(said(s).empty());

    const std::string path = tmp("umm_ambush_near.triggers.json");
    // Malformed: a "near" with no "within", or with no name, refuses the map.
    for (const Json& bad : {Json{{"event", "near"}, {"name", "Kirken"}}, Json{{"event", "near"}, {"within", 2}},
                            Json{{"event", "near"}, {"name", "Kirken"}, {"within", "two"}}}) {
        std::ofstream(path) << Json{{"triggers", {{{"id", "bad"}, {"when", bad}, {"do", Json::array()}}}}}.dump();
        AdventureSession refused;
        const auto err = refused.start(glade(), "data", encounters(false), 1, path);
        CHECK(err.has_value());
    }
}

SUITE("Ambush — only a guard may hide") {
    WorldMap map;
    map.clear(6);
    map.placeObject({{-5, 0}, ObjType::Town, "Home", 1, ""});
    map.placeObject({{0, 0}, ObjType::OldMine, "Old Mine", 0, ""});
    map.setStart(HexCoord{-4, 0});
    const std::string mapPath = tmp("umm_ambush_mine.json");
    REQUIRE(!map.saveJson(mapPath));
    const std::string enc = tmp("umm_ambush_mine.encounters.json");
    std::ofstream(enc) << R"({"objects": {"Old Mine": {"guards": [{"id": "grey_wolf", "count": 2}], "hidden": true}}})";
    AdventureSession s;
    const auto err = s.start(mapPath, "data", enc);
    REQUIRE(err.has_value());
    CHECK(err->find("Old Mine") != std::string::npos && err->find("hidden") != std::string::npos);
}
