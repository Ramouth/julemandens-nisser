// test_spells.cpp — the commander's battle spells: an item that grants a spell
// (items.json "grantsSpells"), the spell a battle can cast (spells.json:
// targeting "all_enemies", a damage amount, usesPerBattle, cooldownRounds), the cast itself
// (CombatEngine::castSpell), the AI's use of it, and the session that carries
// the item from a won fight into every later battle and through a save.
#include "test_runner.h"
#include "adventure/AdventureSession.h"
#include "combat/ArmySpec.h"
#include "combat/CombatAI.h"
#include "combat/CombatEngine.h"
#include <deque>
#include <filesystem>
#include <fstream>

namespace {

using Json = nlohmann::json;
namespace fs = std::filesystem;

std::deque<UnitType> s_types;   // CombatUnit keeps const UnitType*: they must outlive the engines

const UnitType* fighter(const std::string& id, int speed, int hp) {
    UnitType t;
    t.id = t.name = id;
    t.speed = speed;
    t.hitPoints = hp;
    t.attack = 5;
    t.defense = 3;
    t.minDamage = 1;
    t.maxDamage = 2;
    s_types.push_back(std::move(t));
    return &s_types.back();
}

CombatArmy army(bool player, std::vector<std::pair<const UnitType*, int>> stacks) {
    CombatArmy a;
    a.isPlayer = player;
    a.ownerName = player ? "Player" : "Enemy";
    for (const auto& [type, count] : stacks) a.stacks.push_back(CombatUnit::make(type, count, player));
    return a;
}

// Ten flat damage on every enemy stack, once a battle.
const SpellDef& stars() {
    static SpellDef s = [] {
        SpellDef d;
        d.id = "fx_stars";
        d.name = "Stjerneskud";
        d.targeting = "all_enemies";
        d.usesPerBattle = 1;
        SpellEffect e;
        e.type = "damage";
        e.amount = 10;
        d.effects.push_back(e);
        return d;
    }();
    return s;
}

const Json kStars = {{"id", "fx_stars"}, {"name", "Stjerneskud"}, {"school", "jul"}, {"level", 1}, {"manaCost", 0},
                     {"targeting", "all_enemies"}, {"radius", 0}, {"usesPerBattle", 1},
                     {"description", "Stjerneskud regner ned over alle fjender."},
                     {"effects", {{{"type", "damage"}, {"amount", 10}}}}};
const Json kWand = {{"id", "fx_wand"}, {"name", "Tryllestaven"}, {"slot", "weapon"}, {"cursed", false},
                    {"description", "Kaster stjerneskud."}, {"passiveEffects", Json::array()},
                    {"grantsSpells", {"fx_stars"}}};

// The real data directory with other spells and items files.
std::string dataWith(const std::string& name, const Json& extraSpells, const Json& extraItems) {
    const fs::path dir = fs::temp_directory_path() / name;
    fs::create_directories(dir);
    for (const auto& entry : fs::directory_iterator("data"))
        if (entry.is_regular_file())
            fs::copy_file(entry.path(), dir / entry.path().filename(), fs::copy_options::overwrite_existing);
    Json spells = Json::parse(std::ifstream("data/spells.json"));
    for (const auto& s : extraSpells) spells["spells"].push_back(s);
    std::ofstream(dir / "spells.json") << spells.dump();
    Json items = Json::parse(std::ifstream("data/items.json"));
    for (const auto& i : extraItems) items["items"].push_back(i);
    std::ofstream(dir / "items.json") << items.dump();
    return dir.string();
}

std::string wandData() { return dataWith("umm_spell_data", Json::array({kStars}), Json::array({kWand})); }

// Grass, a town, and two bands on the road: the first one carries the wand.
std::string wandMap() {
    WorldMap map;
    map.clear(6);
    for (const auto& [c, t] : map) map.setTile(c, makeTile(Terrain::Grass));
    map.placeObject({{-5, 0}, ObjType::Town, "Home", 1, ""});
    map.placeObject({{-2, 0}, ObjType::Guard, "Wand Thieves", 0, ""});
    map.placeObject({{2, 0}, ObjType::Guard, "Second Band", 0, ""});
    map.setStart(HexCoord{0, 0});
    const std::string path = (fs::temp_directory_path() / "umm_spell_map.json").string();
    CHECK(!map.saveJson(path));
    return path;
}

std::string wandEncounters() {
    const std::string path = (fs::temp_directory_path() / "umm_spell.encounters.json").string();
    std::ofstream(path) << R"({"objects": {
        "Wand Thieves": {"guards": [{"id": "grey_wolf", "count": 2}], "reward": {"Gold": 50, "items": ["fx_wand"]}},
        "Second Band": {"guards": [{"id": "grey_wolf", "count": 4}, {"id": "grey_wolf", "count": 4}], "reward": {"Gold": 50}}}})";
    return path;
}

// Every event of a battle CombatAI plays out, as text (and how many spells were cast).
std::string aiBattle(CombatArmy a, CombatArmy b, uint32_t seed, int* casts = nullptr) {
    CombatEngine eng(std::move(a), std::move(b), 6, seed);
    std::string trace;
    for (int n = 0; n < 2000 && !eng.isOver(); ++n) {
        CombatAI::takeTurn(eng);
        for (const auto& ev : eng.drainEvents()) {
            if (casts && ev.type == CombatEvent::Type::SpellCast) ++*casts;
            trace += std::to_string(static_cast<int>(ev.type)) + ":" + (ev.isPlayer ? "p" : "e") + std::to_string(ev.stackIndex)
                     + ":" + std::to_string(ev.damage) + ":" + std::to_string(ev.remaining) + ";";
        }
    }
    return trace + "=" + std::to_string(static_cast<int>(eng.result())) + "@" + std::to_string(eng.roundNumber());
}

} // namespace

SUITE("Spells — an item's grantsSpells and the spell's battle fields load from data") {
    ResourceManager rm;
    const auto error = rm.load(wandData());
    CHECK(!error.has_value());
    const SpellDef* spell = rm.spell("fx_stars");
    REQUIRE(spell != nullptr);
    CHECK(spell->battleCast());
    CHECK_EQ(spell->battleDamage(), 10);
    CHECK_EQ(spell->usesPerBattle, 1);
    const WondrousItem* wand = rm.item("fx_wand");
    REQUIRE(wand != nullptr);
    CHECK(wand->grantsSpells == std::vector<std::string>{"fx_stars"});
    // The spells the game has always listed are data only: no battle casts them.
    for (const SpellDef* old : rm.allSpells())
        if (old->targeting != "all_enemies") CHECK(!old->battleCast());
}

SUITE("Spells — an item may only grant a spell that exists and that a battle can cast") {
    Json ghost = kWand;
    ghost["grantsSpells"] = {"no_such_spell"};
    ResourceManager unknown;
    const auto e1 = unknown.load(dataWith("umm_spell_data_bad1", Json::array({kStars}), Json::array({ghost})));
    REQUIRE(e1.has_value());
    CHECK(e1->find("fx_wand") != std::string::npos && e1->find("no_such_spell") != std::string::npos);

    Json single = kStars;                                  // a damage spell on one stack: not castable yet
    single["id"] = "fx_single";
    single["targeting"] = "enemy_unit";
    Json wrong = kWand;
    wrong["grantsSpells"] = {"fx_single"};
    ResourceManager uncastable;
    const auto e2 = uncastable.load(dataWith("umm_spell_data_bad2", Json::array({kStars, single}), Json::array({wrong})));
    REQUIRE(e2.has_value());
    CHECK(e2->find("fx_single") != std::string::npos && e2->find("cannot be cast in battle") != std::string::npos);

    Json keepsake = kWand;                                 // a keepsake is read, never used: it grants nothing
    keepsake["kind"] = "keepsake";
    ResourceManager kept;
    CHECK(!kept.load(dataWith("umm_spell_data_keep", Json::array({kStars}), Json::array({keepsake}))));
    REQUIRE(kept.item("fx_wand") != nullptr);
    CHECK(kept.item("fx_wand")->grantsSpells.empty());
}

SUITE("Spells — a cast hits every living enemy stack for the flat amount, and nobody else") {
    const UnitType* nisse = fighter("sp_nisse", 9, 10);
    const UnitType* small = fighter("sp_small", 4, 4);     // 10 damage: two die, the third is wounded by 2
    const UnitType* big   = fighter("sp_big", 3, 25);      // 10 damage: nobody dies, the top one has 15 left
    const UnitType* lone  = fighter("sp_lone", 2, 6);      // one creature of 6: the stack is destroyed
    CombatArmy mine = army(true, {{nisse, 5}});
    CHECK(mine.addSpell(&stars()));
    CHECK(!mine.addSpell(&stars()));                       // the same spell is carried once
    CombatEngine eng(std::move(mine), army(false, {{small, 7}, {big, 3}, {lone, 1}}), 0, 3u);
    REQUIRE(eng.currentTurn().isPlayer);
    const int turn = eng.turnIndex();
    eng.drainEvents();

    CHECK(eng.spellBlocked("fx_stars").empty());
    CHECK(eng.castSpell("fx_stars"));
    const auto& foes = eng.enemyArmy().stacks;
    CHECK_EQ(foes[0].count, 5);
    CHECK_EQ(foes[0].hpLeft, 2);
    CHECK_EQ(foes[0].totalHp(), 7 * 4 - 10);
    CHECK_EQ(foes[1].count, 3);
    CHECK_EQ(foes[1].hpLeft, 15);
    CHECK(foes[2].isDead());
    // The caster's side is untouched: a spell draws no retaliation.
    CHECK_EQ(eng.playerArmy().stacks[0].totalHp(), 50);
    CHECK(!foes[0].hasRetaliated && !foes[1].hasRetaliated);
    // The cast is the commander's: the same stack still has its turn.
    CHECK(eng.currentTurn().isPlayer);
    CHECK_EQ(eng.turnIndex(), turn);
    CHECK(!eng.isOver());
    // The battle record: the side's total is the hit points the other side lost.
    CHECK_EQ(eng.stats().playerDamage, 10 + 10 + 6);
    CHECK_EQ(eng.stats().enemyDamage, 0);

    // Events: the cast with every hit, then damage (and death) per stack, each naming the spell.
    const auto events = eng.drainEvents();
    REQUIRE(events.size() == 5);
    CHECK(events[0].type == CombatEvent::Type::SpellCast);
    CHECK(events[0].isPlayer && events[0].spellId == "fx_stars");
    REQUIRE(events[0].hits.size() == 3);
    CHECK(events[0].hits[0].stackIndex == 0 && !events[0].hits[0].isPlayer);
    CHECK_EQ(events[0].hits[0].damage, 10);
    CHECK_EQ(events[0].hits[0].kills, 2);
    CHECK_EQ(events[0].hits[0].remaining, 5);
    CHECK(!events[0].hits[0].died);
    CHECK_EQ(events[0].hits[1].kills, 0);
    CHECK_EQ(events[0].hits[1].remaining, 3);
    CHECK(events[0].hits[2].died && events[0].hits[2].kills == 1 && events[0].hits[2].remaining == 0);
    CHECK(events[0].hits[2].pos == foes[2].pos);
    CHECK(events[1].type == CombatEvent::Type::UnitDamaged && events[1].stackIndex == 0 && events[1].kills == 2);
    CHECK(events[2].type == CombatEvent::Type::UnitDamaged && events[2].stackIndex == 1 && events[2].damage == 10);
    CHECK(events[3].type == CombatEvent::Type::UnitDamaged && events[3].stackIndex == 2);
    CHECK(events[4].type == CombatEvent::Type::UnitDied && events[4].stackIndex == 2);
    for (size_t i = 1; i < events.size(); ++i) CHECK(events[i].spellId == "fx_stars");

    // Once per battle: the second cast is refused and changes nothing, this turn or a later one.
    CHECK(!eng.spellBlocked("fx_stars").empty());
    CHECK(!eng.castSpell("fx_stars"));
    CHECK_EQ(foes[0].totalHp(), 18);
    CHECK(eng.drainEvents().empty());
    CHECK_EQ(eng.spells(true)[0].usesLeft, 0);
    eng.doDefend();                                        // the stack still acts after the cast
    for (int n = 0; n < 40 && !eng.isOver() && !eng.currentTurn().isPlayer; ++n) eng.doDefend();
    REQUIRE(!eng.isOver() && eng.currentTurn().isPlayer);
    CHECK(!eng.castSpell("fx_stars"));
    // An attack after a cast is an ordinary attack: its damage does not name the spell.
    eng.drainEvents();
    eng.doAttack(1);
    for (const auto& ev : eng.drainEvents()) CHECK(ev.spellId.empty());
}

SUITE("Spells — no spell, no cast; the other side's turn is not the commander's") {
    const UnitType* nisse = fighter("sp_nisse2", 9, 10);
    const UnitType* foe   = fighter("sp_foe2", 4, 4);
    CombatEngine bare(army(true, {{nisse, 5}}), army(false, {{foe, 7}}), 0, 3u);
    REQUIRE(bare.currentTurn().isPlayer);
    CHECK(bare.spells(true).empty());
    CHECK(!bare.spellBlocked("fx_stars").empty());
    CHECK(!bare.castSpell("fx_stars"));
    CHECK_EQ(bare.enemyArmy().stacks[0].totalHp(), 28);

    CombatArmy mine = army(true, {{nisse, 5}});
    mine.addSpell(&stars());
    CombatEngine eng(std::move(mine), army(false, {{foe, 7}}), 0, 3u);
    REQUIRE(eng.currentTurn().isPlayer);
    eng.doDefend();
    REQUIRE(!eng.isOver() && !eng.currentTurn().isPlayer);
    CHECK(!eng.castSpell("fx_stars"));                     // the enemy's turn: its commander has no such spell
    CHECK_EQ(eng.enemyArmy().stacks[0].totalHp(), 28);
    CHECK_EQ(eng.spells(true)[0].usesLeft, 1);             // and the player's is not spent
    CHECK(!eng.castSpell("no_such_spell"));

    SpellDef single = stars();                             // not a spell a battle can cast: never carried
    single.targeting = "enemy_unit";
    CombatArmy other = army(true, {{nisse, 5}});
    CHECK(!other.addSpell(&single));
    CHECK(!other.addSpell(nullptr));
    CHECK(other.spells.empty());
}

SUITE("Spells — a cast that destroys the last enemy stack wins the battle at once") {
    const UnitType* nisse = fighter("sp_nisse3", 9, 10);
    const UnitType* weak  = fighter("sp_weak3", 4, 5);
    CombatArmy mine = army(true, {{nisse, 5}});
    mine.addSpell(&stars());
    CombatEngine eng(std::move(mine), army(false, {{weak, 2}, {weak, 1}}), 0, 3u);
    REQUIRE(eng.currentTurn().isPlayer);
    eng.drainEvents();
    CHECK(eng.castSpell("fx_stars"));
    CHECK(eng.result() == CombatResult::PlayerWon);
    const auto events = eng.drainEvents();
    REQUIRE(!events.empty());
    CHECK(events.back().type == CombatEvent::Type::BattleEnded && events.back().result == CombatResult::PlayerWon);
    CHECK(!eng.castSpell("fx_stars"));
}

SUITE("Spells — CombatAI casts on the side's first turn, once; battles without a spell are what they were") {
    const UnitType* nisse = fighter("sp_nisse4", 6, 10);
    const UnitType* foe   = fighter("sp_foe4", 5, 8);
    auto mine = [&](bool spell) {
        CombatArmy a = army(true, {{nisse, 8}, {nisse, 6}});
        if (spell) a.addSpell(&stars());
        return a;
    };
    auto theirs = [&] { return army(false, {{foe, 9}, {foe, 7}}); };

    // Without the spell: nothing is cast, and a seed replays exactly.
    int none = 0;
    const std::string plain = aiBattle(mine(false), theirs(), 11u, &none);
    CHECK_EQ(none, 0);
    CHECK(plain == aiBattle(mine(false), theirs(), 11u));
    // With it: exactly one cast, and that battle replays exactly too.
    int casts = 0;
    const std::string starred = aiBattle(mine(true), theirs(), 11u, &casts);
    CHECK_EQ(casts, 1);
    CHECK(starred == aiBattle(mine(true), theirs(), 11u));
    CHECK(starred != plain);

    // The cast comes before the first stack of that side acts, and takes no dice:
    // the damage RNG is where it was (the same strike follows either way).
    CombatEngine eng(mine(true), theirs(), 0, 5u);
    REQUIRE(eng.currentTurn().isPlayer);
    eng.drainEvents();
    CombatAI::takeTurn(eng);
    const auto events = eng.drainEvents();
    REQUIRE(!events.empty());
    CHECK(events[0].type == CombatEvent::Type::SpellCast);
    CHECK_EQ(eng.spells(true)[0].usesLeft, 0);
    CHECK(events.size() > 3);                              // and the stack then took its own turn
}

SUITE("Spells — the won wand is the commander's in every later battle, and survives a save") {
    const std::string data = wandData();
    AdventureSession s;
    REQUIRE(!s.start(wandMap(), data, wandEncounters(), 4));
    s.setArmy({{"levy_spearman", 30}});
    CHECK(s.battleSpells().empty());                       // no wand yet: nothing to cast
    CHECK(s.armyBonus().spells.empty());

    s.travel({-2, 0});
    REQUIRE(s.pendingEncounter().has_value());
    s.resolveEncounter(true);
    CHECK(s.hasItem("fx_wand"));
    CHECK(s.battleSpells() == std::vector<std::string>{"fx_stars"});   // carried is enough: it need not be worn
    CHECK(s.equipped().empty());
    CHECK(s.armyBonus().spells == std::vector<std::string>{"fx_stars"});

    const Json save = s.saveState();
    AdventureSession loaded;
    REQUIRE(!loaded.start(wandMap(), data, wandEncounters(), 4));
    CHECK(loaded.battleSpells().empty());
    CHECK(!loaded.loadState(save));
    CHECK(loaded.hasItem("fx_wand"));
    CHECK(loaded.battleSpells() == std::vector<std::string>{"fx_stars"});

    // The auto-battle (demo_bot, rivals) fights with it: the spell is spent in the fight.
    int left = -1, without = -1;
    loaded.autoBattle(loaded.army(), {{"grey_wolf", 4}, {"grey_wolf", 4}}, {}, loaded.armyBonus(),
                      [&](const CombatEngine& e) { if (!e.spells(true).empty()) left = e.spells(true)[0].usesLeft; });
    CHECK_EQ(left, 0);
    loaded.autoBattle(loaded.army(), {{"grey_wolf", 4}, {"grey_wolf", 4}}, {}, {},
                      [&](const CombatEngine& e) { without = static_cast<int>(e.spells(true).size()); });
    CHECK_EQ(without, 0);
}

SUITE("Spells — an army written down carries its commander's spells (battle_sim --spells)") {
    Json single = kStars;
    single["id"] = "fx_single";
    single["targeting"] = "enemy_unit";
    ResourceManager rm;
    REQUIRE(!rm.load(dataWith("umm_spell_data_spec", Json::array({kStars, single}), Json::array({kWand}))));
    ArmySpec spec;
    spec.pieces.push_back(ArmyPiece::stack("levy_spearman", 10));
    spec.spells = {"fx_stars"};
    CombatArmy built;
    CHECK(!buildArmy(spec, rm, true, built));
    REQUIRE(built.spells.size() == 1);
    CHECK(built.spells[0].def == rm.spell("fx_stars") && built.spells[0].usesLeft == 1);
    spec.spells = {"fx_single"};
    CHECK(buildArmy(spec, rm, true, built).has_value());   // a spell no battle casts is an error, not silence
}

namespace {

// Stjerneskud as data/spells.json has it: no limit on casts, five rounds between them.
const SpellDef& coolStars() {
    static SpellDef s = [] {
        SpellDef d = stars();
        d.id = "fx_cool_stars";
        d.usesPerBattle = 0;
        d.cooldownRounds = 5;
        return d;
    }();
    return s;
}

// Defend every turn until the player side is up in a later round than now.
void nextPlayerRound(CombatEngine& eng) {
    const int round = eng.roundNumber();
    for (int n = 0; n < 200 && !eng.isOver() && (eng.roundNumber() == round || !eng.currentTurn().isPlayer); ++n) eng.doDefend();
}

} // namespace

SUITE("Spells — a cooldown: cast in round 1, refused (with the rounds left) in rounds 2-5, castable in round 6") {
    const UnitType* nisse = fighter("sp_nisse6", 9, 10);
    const UnitType* wall  = fighter("sp_wall6", 4, 500);  // takes casts all battle and lives
    CombatArmy mine = army(true, {{nisse, 5}});
    CHECK(coolStars().battleCast());
    CHECK(mine.addSpell(&coolStars()));
    CHECK_EQ(mine.spells[0].usesLeft, -1);                 // no limit on uses
    CombatEngine eng(std::move(mine), army(false, {{wall, 3}}), 0, 3u);
    REQUIRE(eng.currentTurn().isPlayer && eng.roundNumber() == 1);
    CHECK_EQ(eng.spellCooldownLeft(eng.spells(true)[0]), 0);
    CHECK(eng.castSpell("fx_cool_stars"));
    CHECK_EQ(eng.enemyArmy().stacks[0].totalHp(), 1500 - 10);
    CHECK_EQ(eng.spells(true)[0].usesLeft, -1);            // still no limit after a cast
    CHECK_EQ(eng.spellCooldownLeft(eng.spells(true)[0]), 5);
    CHECK(eng.spellBlocked("fx_cool_stars") == "Stjerneskud er klar igen om 5 runder.");
    CHECK(!eng.castSpell("fx_cool_stars"));                 // not twice in the same round either

    for (int round = 2; round <= 5; ++round) {
        nextPlayerRound(eng);
        REQUIRE(!eng.isOver() && eng.currentTurn().isPlayer);
        CHECK_EQ(eng.roundNumber(), round);
        const int left = 6 - round;
        CHECK_EQ(eng.spellCooldownLeft(eng.spells(true)[0]), left);
        CHECK(eng.spellBlocked("fx_cool_stars")
              == "Stjerneskud er klar igen om " + std::to_string(left) + (left == 1 ? " runde." : " runder."));
        CHECK(!eng.castSpell("fx_cool_stars"));
        CHECK_EQ(eng.enemyArmy().stacks[0].totalHp(), 1500 - 10);
    }
    nextPlayerRound(eng);
    REQUIRE(!eng.isOver() && eng.currentTurn().isPlayer);
    CHECK_EQ(eng.roundNumber(), 6);
    CHECK_EQ(eng.spellCooldownLeft(eng.spells(true)[0]), 0);
    CHECK(eng.spellBlocked("fx_cool_stars").empty());
    CHECK(eng.castSpell("fx_cool_stars"));
    CHECK_EQ(eng.enemyArmy().stacks[0].totalHp(), 1500 - 20);
    CHECK_EQ(eng.spellCooldownLeft(eng.spells(true)[0]), 5);   // and the wait starts again from round 6

    // A spell with both limits: a use spent and a cooldown; spent wins once none are left.
    SpellDef twice = coolStars();
    twice.id = "fx_twice";
    twice.usesPerBattle = 1;
    CombatArmy other = army(true, {{nisse, 5}});
    other.addSpell(&twice);
    CHECK_EQ(other.spells[0].usesLeft, 1);
    CombatEngine once(std::move(other), army(false, {{wall, 3}}), 0, 3u);
    REQUIRE(once.currentTurn().isPlayer);
    CHECK(once.castSpell("fx_twice"));
    for (int n = 0; n < 6; ++n) nextPlayerRound(once);
    REQUIRE(!once.isOver() && once.roundNumber() >= 7);
    CHECK(once.spellBlocked("fx_twice") == "Stjerneskud er brugt i denne kamp.");

    // No limit and no cooldown is not a spell a battle may carry.
    SpellDef endless = coolStars();
    endless.cooldownRounds = 0;
    CHECK(!endless.battleCast());
    CombatArmy third = army(true, {{nisse, 5}});
    CHECK(!third.addSpell(&endless));
}

SUITE("Spells — the loader refuses unlimited casts without a cooldown, and negative limits; stjerneskud has its cooldown") {
    Json endless = kStars;
    endless["usesPerBattle"] = 0;
    ResourceManager bad;
    const auto e1 = bad.load(dataWith("umm_spell_data_endless", Json::array({endless}), Json::array({kWand})));
    REQUIRE(e1.has_value());
    CHECK(e1->find("fx_stars") != std::string::npos && e1->find("cooldownRounds") != std::string::npos);

    Json negative = kStars;
    negative["cooldownRounds"] = -1;
    ResourceManager neg;
    const auto e2 = neg.load(dataWith("umm_spell_data_negative", Json::array({negative}), Json::array({kWand})));
    REQUIRE(e2.has_value());
    CHECK(e2->find("fx_stars") != std::string::npos && e2->find("negative") != std::string::npos);

    Json cooled = endless;
    cooled["cooldownRounds"] = 5;
    ResourceManager ok;
    CHECK(!ok.load(dataWith("umm_spell_data_cooled", Json::array({cooled}), Json::array({kWand}))));
    REQUIRE(ok.spell("fx_stars") != nullptr);
    CHECK_EQ(ok.spell("fx_stars")->cooldownRounds, 5);
    CHECK(ok.spell("fx_stars")->battleCast());

    // The game's own: Tryllestaven's Stjerneskud, ready again five rounds after a cast.
    ResourceManager game;
    REQUIRE(!game.load("data"));
    const SpellDef* real = game.spell("stjerneskud");
    REQUIRE(real != nullptr);
    CHECK_EQ(real->usesPerBattle, 0);
    CHECK_EQ(real->cooldownRounds, 5);
    CHECK(real->battleCast());
    REQUIRE(game.item("tryllestav") != nullptr);
    CHECK(game.item("tryllestav")->grantsSpells == std::vector<std::string>{"stjerneskud"});
}

SUITE("Spells — CombatAI casts again each time the cooldown is over, in a long battle") {
    const UnitType* nisse = fighter("sp_nisse7", 6, 100);
    const UnitType* wall  = fighter("sp_wall7", 5, 60);
    auto play = [&](uint32_t seed, std::vector<int>* rounds) {
        CombatArmy mine = army(true, {{nisse, 4}, {nisse, 3}});
        mine.addSpell(&coolStars());
        CombatEngine eng(std::move(mine), army(false, {{wall, 3}, {wall, 2}}), 6, seed);
        std::string trace;
        for (int n = 0; n < 2000 && !eng.isOver(); ++n) {
            const int round = eng.roundNumber();           // a cast opens the turn: it is this round's
            CombatAI::takeTurn(eng);
            for (const auto& ev : eng.drainEvents()) {
                if (ev.type == CombatEvent::Type::SpellCast) rounds->push_back(round);
                trace += std::to_string(static_cast<int>(ev.type)) + ":" + std::to_string(ev.damage) + ";";
            }
        }
        return trace + "@" + std::to_string(eng.roundNumber());
    };
    std::vector<int> rounds, again;
    const std::string first = play(13u, &rounds);
    REQUIRE(rounds.size() >= 3);
    CHECK_EQ(rounds[0], 1);                                // the first turn that may
    for (size_t i = 1; i < rounds.size(); ++i) CHECK_EQ(rounds[i] - rounds[i - 1], 5);   // and each time it is ready
    CHECK(first == play(13u, &again));                     // and it replays exactly
    CHECK(again == rounds);
}
