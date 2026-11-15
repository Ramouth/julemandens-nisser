// test_regalia.cpp — the world's history and the King's regalia (world.json,
// WorldDef.h): loading and validation, the regalia ledger (story flags
// "holder.<piece>": seeded at start, "hero" on any gain, take_item's "to" or
// "lost" on a loss), the "regalia" condition leaf, and the ledger across save/load.
#include "test_runner.h"
#include "adventure/AdventureSession.h"
#include "adventure/Condition.h"
#include "core/ResourceManager.h"
#include "world/WorldDef.h"
#include <filesystem>
#include <fstream>
#include <set>
#include <sstream>

namespace {

using Json = nlohmann::json;
namespace fs = std::filesystem;

std::string readFile(const std::string& path) {
    std::ifstream f(path);
    std::stringstream ss;
    ss << f.rdbuf();
    return ss.str();
}

Json fixtureWorld() { return Json::parse(readFile("tests/fixtures/world.json")); }

const std::set<std::string> kFixtureItems = {"red_hand_sword", "kings_shield", "kings_armour", "kings_crown"};

// The fixture with one change applied, parsed; the error ("" = it loaded).
std::string rejectWith(const std::function<void(Json&)>& change) {
    Json world = fixtureWorld();
    change(world);
    WorldDef out;
    auto err = parseWorldDef(world.dump(), [](const std::string& id) { return kFixtureItems.count(id) > 0; }, out);
    return err.value_or("");
}

// A copy of data/ (top-level files) whose world.json is the fixture, so the
// ledger tests do not depend on the story's world. Items the fixture names
// and items.json lacks are added as plain commander items.
std::string fixtureData(const std::string& name, const std::string& worldText = "") {
    const fs::path dir = fs::temp_directory_path() / ("umm_regalia_" + name);
    fs::remove_all(dir);
    fs::create_directories(dir);
    for (const auto& entry : fs::directory_iterator("data"))
        if (entry.is_regular_file() && entry.path().extension() == ".json")
            fs::copy_file(entry.path(), dir / entry.path().filename());
    Json items = Json::parse(readFile((dir / "items.json").string()));
    std::set<std::string> have;
    for (const auto& it : items["items"]) have.insert(it.value("id", ""));
    for (const auto& id : kFixtureItems)
        if (!have.count(id)) items["items"].push_back({{"id", id}, {"name", id}, {"slot", "weapon"}});
    for (auto& it : items["items"])                 // the crown is worn: a helm, +1 attack and defence
        if (it.value("id", "") == "kings_crown") {
            it["slot"] = "helm";
            it["cursed"] = false;
            it["passiveEffects"] = {{{"stat", "attack"}, {"amount", 1}}, {{"stat", "defense"}, {"amount", 1}}};
        }
    std::ofstream(dir / "items.json") << items.dump();
    std::ofstream(dir / "world.json") << (worldText.empty() ? fixtureWorld().dump() : worldText);
    return dir.string();
}

// A small grass map: the hero starts on the Shrine (an offer stands there).
std::string fieldMap() {
    WorldMap map;
    map.clear(4);
    for (const auto& [c, t] : map) map.setTile(c, makeTile(Terrain::Grass));
    map.placeObject({{0, 0}, ObjType::QuestGiver, "Shrine", 0, ""});
    map.setStart(HexCoord{0, 0});
    const std::string path = (fs::temp_directory_path() / "umm_regalia_field.json").string();
    map.saveJson(path);
    return path;
}

std::string writeTriggers(const std::string& name, const Json& j) {
    const std::string path = (fs::temp_directory_path() / ("umm_regalia_" + name + ".triggers.json")).string();
    std::ofstream(path) << j.dump();
    return path;
}

// Gaining the shield hands the sword to the Red Banner; gaining the crown loses the
// armour. The Shrine asks for the crown (offer "tithe", open from the start).
const Json kHandOvers = {{"triggers", {
    {{"id", "open"}, {"when", {{"event", "start"}}}, {"do", {{{"offer", "tithe"}}}}},
    {{"id", "banner"}, {"when", {{"event", "item"}, {"item", "kings_shield"}}},
     {"do", {{{"take_item", "red_hand_sword"}, {"to", "red_banner"}}}}},
    {{"id", "drop"}, {"when", {{"event", "item"}, {"item", "kings_crown"}}},
     {"do", {{{"take_item", "kings_armour"}}}}}}},
    {"offers", {{{"id", "tithe"}, {"label", "Leave the sword"}, {"at", "Shrine"}, {"item", "kings_crown"}}}}};

Json holderOf(const AdventureSession& s, const std::string& piece) {
    return s.flags().value(WorldDef::holderFlag(piece), Json(nullptr));
}

} // namespace

SUITE("World — data/world.json loads: realms, regalia and their items agree") {
    ResourceManager rm;
    CHECK(!rm.load("data"));
    const WorldDef& w = rm.world();
    CHECK(fs::exists("data/world.json"));
    CHECK_EQ(w.realms.size(), size_t(5));
    CHECK_EQ(w.regalia.size(), size_t(4));
    CHECK(!w.history.empty());
    CHECK(w.realm(w.king.seat) != nullptr);
    for (const auto& p : w.regalia) {
        CHECK(rm.item(p.item) != nullptr);          // every piece is a real item
        CHECK(w.realm(p.holder) != nullptr);        // and begins with a realm
    }
    for (const auto& r : w.realms)
        if (!r.piece.empty()) CHECK(w.piece(r.piece) != nullptr);
    CHECK(w.pieceForItem("red_hand_sword") && w.pieceForItem("red_hand_sword")->id == "sword");
    CHECK(w.pieceForItem("dog_tag") == nullptr);
}

SUITE("World — the fixture parses in the story builder's shape") {
    CHECK_EQ(rejectWith([](Json&) {}), "");
    WorldDef w;
    CHECK(!parseWorldDef(fixtureWorld().dump(), [](const std::string& id) { return kFixtureItems.count(id) > 0; }, w));
    CHECK_EQ(w.king.mark, "red_hand");
    CHECK_EQ(w.realm("north")->piece, "shield");
    CHECK_EQ(w.piece("crown")->holder, "ummnatur");
    CHECK_EQ(w.history.size(), size_t(2));
    CHECK_EQ(WorldDef::holderFlag("sword"), "holder.sword");
}

SUITE("World — malformed data stops the load with its path") {
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"][2]["holder"] = "nowhere"; }), "regalia[2].holder: unknown realm 'nowhere'");
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"][1]["item"] = "no_such"; }), "regalia[1].item: unknown item 'no_such'");
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"][0].erase("name"); }), "regalia[0].name: missing");
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"][0]["holder"] = 3; }), "regalia[0].holder: wants a string");
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"][1]["id"] = "sword"; }), "regalia[1].id: 'sword' twice");
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"][1]["item"] = "red_hand_sword"; }),
              "regalia[1].item: 'red_hand_sword' is already another piece");
    CHECK_EQ(rejectWith([](Json& w) { w["realms"][0]["piece"] = "sceptre"; }), "realms[0].piece: unknown piece 'sceptre'");
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"].erase(3); }), "realms[3].piece: unknown piece 'crown'");
    CHECK_EQ(rejectWith([](Json& w) { w["realms"][1]["piece"] = "sword"; }), "realms[1].piece: 'sword' belongs to another realm");
    CHECK_EQ(rejectWith([](Json& w) { w["realms"][1]["id"] = "marches"; }), "realms[1].id: 'marches' twice");
    CHECK_EQ(rejectWith([](Json& w) { w["king"]["seat"] = "nowhere"; }), "king.seat: unknown realm 'nowhere'");
    CHECK_EQ(rejectWith([](Json& w) { w["history"][1] = 3; }), "history[1]: wants a string");
    CHECK_EQ(rejectWith([](Json& w) { w["regalia"] = Json::object(); }), "regalia: wants a list");

    // Through the registry: the file's path, then the problem.
    const std::string dir = fixtureData("bad", [] { Json w = fixtureWorld(); w["regalia"][2]["holder"] = "nowhere"; return w.dump(); }());
    ResourceManager rm;
    auto err = rm.load(dir);
    CHECK(err.has_value());
    CHECK_EQ(err.value_or(""), dir + "/world.json: regalia[2].holder: unknown realm 'nowhere'");
    CHECK(rm.world().regalia.empty());
    ResourceManager none;                           // optional: no world.json, no regalia
    const std::string bare = fixtureData("bare");
    fs::remove(bare + "/world.json");
    CHECK(!none.load(bare));
    CHECK(none.world().regalia.empty());
}

SUITE("Regalia ledger — seeded at start from world.json, unless already set") {
    const std::string data = fixtureData("seed");
    AdventureSession s;
    CHECK(!s.start(fieldMap(), data, "", 1));
    CHECK(holderOf(s, "sword") == "marches");
    CHECK(holderOf(s, "shield") == "north");
    CHECK(holderOf(s, "armour") == "under");
    CHECK(holderOf(s, "crown") == "ummnatur");
    CHECK_EQ(s.regaliaCarried(), 0);

    CampaignState carry;                            // the campaign remembers who holds the sword
    carry.flags = {{"holder.sword", "red_banner"}};
    AdventureSession next;
    CHECK(!next.start(fieldMap(), data, "", 1, "", carry));
    CHECK(holderOf(next, "sword") == "red_banner");
    CHECK(holderOf(next, "shield") == "north");

    CampaignState carried;                          // an older campaign: the hero carries it, no flag yet
    carried.carried = true;
    carried.items = {"red_hand_sword"};
    AdventureSession old;
    CHECK(!old.start(fieldMap(), data, "", 1, "", carried));
    CHECK(holderOf(old, "sword") == "hero");
    CHECK_EQ(old.regaliaCarried(), 1);
}

SUITE("Regalia ledger — any gain makes the piece the hero's; others leave no flag") {
    AdventureSession s;
    CHECK(!s.start(fieldMap(), fixtureData("gain"), "", 1,
                   writeTriggers("gain", {{"triggers", {{{"id", "gift"}, {"when", {{"event", "start"}}},
                                                         {"do", {{{"item", "kings_crown"}}}}}}}})));
    CHECK(holderOf(s, "crown") == "hero");          // the story's "item" action
    s.addItem("red_hand_sword");                    // the bridge's add_item, pickups, rewards
    CHECK(holderOf(s, "sword") == "hero");
    s.addItem("dog_tag");
    CHECK(!s.flags().contains("holder.dog_tag"));
    CHECK_EQ(s.regaliaCarried(), 2);
}

SUITE("Regalia ledger — take_item hands a piece to \"to\", else it is lost") {
    AdventureSession s;
    CHECK(!s.start(fieldMap(), fixtureData("take"), "", 1, writeTriggers("take", kHandOvers)));
    s.addItem("red_hand_sword");
    s.addItem("kings_armour");
    s.equip("red_hand_sword");                      // worn or not, it leaves
    s.addItem("kings_shield");                      // trigger: the sword to the Red Banner
    CHECK(!s.hasItem("red_hand_sword"));
    CHECK(holderOf(s, "sword") == "red_banner");
    CHECK(holderOf(s, "shield") == "hero");
    for (const auto& [slot, id] : s.equipped()) CHECK(id != "red_hand_sword");
    s.addItem("kings_crown");                       // trigger: the armour, no "to"
    CHECK(!s.hasItem("kings_armour"));
    CHECK(holderOf(s, "armour") == "lost");
    CHECK(!s.takeItem("kings_armour", "north"));    // not carried: nothing changes
    CHECK(holderOf(s, "armour") == "lost");
    CHECK(s.takeItem("kings_shield", "north"));     // straight back to a realm
    CHECK(holderOf(s, "shield") == "north");
    const ArmyBonus bare = s.armyBonus();
    CHECK(!s.equip("kings_crown"));                 // worn when it is paid away
    CHECK(s.equipped().count("helm") && s.equipped().at("helm") == "kings_crown");
    CHECK_EQ(s.armyBonus().attack, bare.attack + 1);
    CHECK_EQ(s.acceptOffer("tithe").value_or("ok"), std::string("ok"));   // a piece paid for an offer is lost too
    CHECK(!s.hasItem("kings_crown"));
    for (const auto& [slot, id] : s.equipped()) CHECK(id != "kings_crown");   // taken off
    CHECK_EQ(s.armyBonus().attack, bare.attack);    // and its stats no longer apply
    CHECK_EQ(s.armyBonus().defense, bare.defense);
    CHECK(holderOf(s, "crown") == "lost");
    CHECK_EQ(s.regaliaCarried(), 0);
}

SUITE("Regalia ledger — \"to\" is checked when the triggers load") {
    auto loads = [](const std::string& name, const Json& action) {
        AdventureSession s;
        return !s.start(fieldMap(), "data", "", 1,
                        writeTriggers(name, {{"triggers", {{{"id", "t"}, {"when", {{"event", "start"}}}, {"do", {action}}}}}}));
    };
    CHECK(loads("to_ok", {{"take_item", "red_hand_sword"}, {"to", "red_banner"}}));
    CHECK(!loads("to_alone", {{"to", "red_banner"}}));
    CHECK(!loads("to_empty", {{"take_item", "red_hand_sword"}, {"to", ""}}));
    CHECK(!loads("to_number", {{"take_item", "red_hand_sword"}, {"to", 3}}));
}

SUITE("Condition — regalia leaf counts the pieces the hero carries") {
    CHECK(!Condition::validate(Json{{"regalia", {{">=", 2}}}}));
    CHECK(!Condition::validate(Json{{"regalia", {{"==", 0}}}}));
    CHECK(Condition::validate(Json{{"regalia", 2}}).has_value());
    CHECK(Condition::validate(Json{{"regalia", {{">=", "two"}}}}).has_value());
    CHECK(Condition::validate(Json{{"regalia", {{">=", 1}}}, {"of", "sword"}}).has_value());
    CHECK_EQ(Condition::validate(Json{{"regalia", {{"~", 1}}}}, "t").value_or(""),
              "t.regalia: wants exactly one of \">=\", \">\", \"<=\", \"<\", \"==\"");

    AdventureSession s;
    CHECK(!s.start(fieldMap(), fixtureData("leaf"), "", 1));
    CHECK(Condition::eval(Json{{"regalia", {{"==", 0}}}}, s));
    CHECK(!Condition::eval(Json{{"regalia", {{">=", 1}}}}, s));
    s.addItem("red_hand_sword");
    s.addItem("kings_crown");
    s.addItem("dog_tag");                           // not a piece
    CHECK(Condition::eval(Json{{"regalia", {{">=", 2}}}}, s));
    CHECK(!Condition::eval(Json{{"regalia", {{">", 2}}}}, s));
    CHECK(Condition::eval(Json{{"regalia", {{"<", 4}}}}, s));
    s.takeItem("kings_crown");
    CHECK(Condition::eval(Json{{"regalia", {{"<=", 1}}}}, s));
}

SUITE("Regalia ledger — survives save and load; an older save is seeded") {
    const std::string data = fixtureData("save");
    AdventureSession s;
    CHECK(!s.start(fieldMap(), data, "", 1, writeTriggers("save", kHandOvers)));
    s.addItem("red_hand_sword");
    s.addItem("kings_shield");                      // sword → red_banner
    CHECK(s.takeItem("kings_shield", "smugglers"));
    s.addItem("kings_armour");
    Json save = s.saveState();
    CHECK(!save.is_null());

    AdventureSession b;
    CHECK(!b.loadState(Json::parse(save.dump())));
    CHECK(holderOf(b, "sword") == "red_banner");
    CHECK(holderOf(b, "shield") == "smugglers");
    CHECK(holderOf(b, "armour") == "hero");
    CHECK(holderOf(b, "crown") == "ummnatur");
    CHECK_EQ(b.regaliaCarried(), 1);

    Json older = save;                              // before the ledger: no holder flags
    for (const char* piece : {"sword", "shield", "armour", "crown"}) older["flags"].erase(WorldDef::holderFlag(piece));
    AdventureSession c;
    CHECK(!c.loadState(older));
    CHECK(holderOf(c, "armour") == "hero");         // carried
    CHECK(holderOf(c, "sword") == "marches");       // world.json's
}

SUITE("Session — started() only after a start or load that succeeded") {
    const std::string data = fixtureData("started");
    const std::string bad = writeTriggers("started_bad", {{"triggers", {{{"id", "t"}, {"when", {{"event", "start"}}},
                                                                         {"if", {{"regalia", 2}}}, {"do", Json::array()}}}}});
    AdventureSession s;
    CHECK(!s.started());
    CHECK(s.start(fieldMap(), data, "", 1, bad).has_value());   // fails after the registry has loaded
    CHECK(!s.started());
    CHECK(!s.start(fieldMap(), data, "", 1));
    CHECK(s.started());
    Json save = s.saveState();
    CHECK(s.start(fieldMap(), data, "", 1, bad).has_value());   // a failed restart: no longer started
    CHECK(!s.started());

    AdventureSession loaded;
    CHECK(!loaded.loadState(save));
    CHECK(loaded.started());
    Json damaged = save;
    damaged.erase("moves");                         // the replay succeeds, the rest does not
    CHECK(loaded.loadState(damaged).has_value());
    CHECK(!loaded.started());
}
