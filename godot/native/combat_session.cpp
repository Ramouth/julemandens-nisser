#include "combat_session.h"
#include "combat/CombatAI.h"
#include "combat/Skirmish.h"
#include <algorithm>
#include <queue>
#include <stdexcept>
#include <unordered_map>
#include <unordered_set>

using Json = CombatSession::Json;
namespace {
Json hex(HexCoord cell) { return {cell.q, cell.r}; }
std::string key(bool player, int index) { return std::string(player ? "p" : "e") + std::to_string(index); }
const char* result_name(CombatResult result) {
    switch (result) {
    case CombatResult::PlayerWon: return "victory";
    case CombatResult::EnemyWon: return "defeat";
    case CombatResult::Retreated: return "retreat";
    default: return "ongoing";
    }
}
const char* side_name(bool player) { return player ? "player" : "enemy"; }
}

ArmySpec CombatSession::army_spec(const Json& input) {
    // Troop stacks {"id", "count"}, companions {"id", "level", "companion": true} and
    // class characters {"class", "level", "branches": [...]}; ArmyRule says how many.
    if (!input.is_array() || input.empty()) throw std::runtime_error(ArmyRule::problem(0, 0));
    ArmySpec spec;
    for (const auto& entry : input) {
        ArmyPiece piece;
        if (entry.contains("class")) {
            piece = ArmyPiece::character(entry.at("class").get<std::string>(), entry.value("level", 1),
                                         entry.value("branches", std::vector<std::string>{}));
            piece.morale = entry.value("morale", 0);
        } else if (entry.value("companion", false)) {
            piece = ArmyPiece::companion(entry.at("id").get<std::string>(), entry.value("level", 1));
            piece.morale = entry.value("morale", 0);
        } else {
            piece = ArmyPiece::stack(entry.at("id").get<std::string>(), entry.at("count").get<int>());
            // Commander's items and town buildings (e.g. Drill Yard) help every troop stack.
            piece.attackBonus  = entry.value("attack_bonus", 0);
            piece.defenseBonus = entry.value("defense_bonus", 0);
            piece.speedBonus   = entry.value("speed_bonus", 0);
            piece.readiedShot  = entry.value("readied_shot", false);
            piece.bitten       = entry.value("bitten", false);
        }
        spec.pieces.push_back(std::move(piece));
    }
    return spec;
}

CombatArmy CombatSession::make_army(const Json& input, bool player) const {
    CombatArmy army;
    if (auto error = buildArmy(army_spec(input), *resources_, player, army)) throw std::runtime_error(*error);
    army.ownerName = player ? "Expedition" : "Dungeon guards";
    return army;
}

Json CombatSession::start(const std::string& data_dir, const Json& army, const Json& encounter) {
    return begin(data_dir, army, encounter, nullptr);
}

const ResourceManager* CombatSession::setup_resources(const std::string& data_dir, std::string& error) {
    if (setup_ && setup_dir_ == data_dir) return setup_.get();
    auto loaded = std::make_unique<ResourceManager>();
    if (auto problem = loaded->load(data_dir)) { error = *problem; return nullptr; }
    setup_ = std::move(loaded);
    setup_dir_ = data_dir;
    return setup_.get();
}

Json CombatSession::skirmish_catalog(const std::string& data_dir) {
    std::string error;
    const ResourceManager* resources = setup_resources(data_dir, error);
    if (!resources) return failure(error);
    Json out = Skirmish::catalog(*resources);
    out["ok"] = true;
    return out;
}

Json CombatSession::skirmish_check(const std::string& data_dir, const Json& army, int budget) {
    std::string error;
    const ResourceManager* resources = setup_resources(data_dir, error);
    if (!resources) return {{"ok", false}, {"cost", 0}, {"left", budget}, {"error", error}, {"detail", error}};
    try {
        const Skirmish::Check check = Skirmish::check(army_spec(army), *resources, budget);
        return {{"ok", check.ok}, {"cost", check.cost}, {"left", check.left}, {"error", check.error}, {"detail", check.detail}};
    } catch (const std::exception& problem) {   // a malformed entry, or no army at all
        return {{"ok", false}, {"cost", 0}, {"left", budget}, {"error", problem.what()}, {"detail", problem.what()}};
    }
}

Json CombatSession::army_json(const ArmySpec& spec) {
    Json out = Json::array();
    for (const ArmyPiece& piece : spec.pieces) {
        switch (piece.kind) {
        case ArmyPiece::Kind::Stack:          out.push_back({{"id", piece.id}, {"count", piece.count}}); break;
        case ArmyPiece::Kind::Companion:      out.push_back({{"id", piece.id}, {"level", piece.level}, {"companion", true}}); break;
        case ArmyPiece::Kind::ClassCharacter: out.push_back({{"class", piece.id}, {"level", piece.level}, {"branches", piece.branches}}); break;
        }
    }
    return out;
}

Json CombatSession::skirmish_suggest(const std::string& data_dir, const std::string& faction, int budget, uint32_t seed) {
    std::string error;
    const ResourceManager* resources = setup_resources(data_dir, error);
    if (!resources) return {{"ok", false}, {"army", Json::array()}, {"cost", 0}, {"left", budget}, {"error", error}};
    const Skirmish::Suggestion made = Skirmish::suggest(*resources, faction, budget, seed);
    return {{"ok", made.check.ok}, {"army", army_json(made.army)}, {"cost", made.check.cost}, {"left", made.check.left},
            {"error", made.check.error}};
}

Json CombatSession::skirmish_start(const std::string& data_dir, const Json& first, const Json& second, const Json& options) {
    try {
        const int budget = options.value("budget", 0);
        const bool swap = options.value("swap_sides", false);
        Json costs = {{"first", 0}, {"second", 0}};
        if (budget > 0) {   // both armies must fit the purse they were given
            const Json a = skirmish_check(data_dir, first, budget), b = skirmish_check(data_dir, second, budget);
            if (!a.value("ok", false)) return failure("First army: " + a.value("error", std::string{}));
            if (!b.value("ok", false)) return failure("Second army: " + b.value("error", std::string{}));
            costs = {{"first", a.at("cost")}, {"second", b.at("cost")}};
        }
        Json encounter = {{"guards", swap ? first : second}, {"layout", options.value("layout", std::string("field"))}};
        if (options.contains("seed")) encounter["seed"] = options.at("seed");
        if (options.contains("control")) encounter["control"] = options.at("control");
        const Json skirmish = {{"swap_sides", swap}, {"first_army", side_name(!swap)}, {"second_army", side_name(swap)},
                               {"budget", budget}, {"cost", costs}};
        return begin(data_dir, swap ? second : first, encounter, skirmish);
    } catch (const std::exception& error) {
        return failure(error.what());
    }
}

Json CombatSession::begin(const std::string& data_dir, const Json& army, const Json& encounter, const Json& skirmish) {
    if (engine_ && (!engine_->isOver() || awaiting_animation_))
        return failure("Gør den nuværende kamp færdig først.");
    engine_.reset();
    resources_ = std::make_unique<ResourceManager>();
    try {
        if (auto error = resources_->load(data_dir)) return failure(*error);
        reward_ = encounter.value("reward", std::string{});
        // Who orders each side: the player side a human; the enemy side the AI, or a second human (hotseat).
        const Json control = encounter.value("control", Json::object());
        const std::string playerControl = control.value("player", std::string("human"));
        const std::string enemyControl = control.value("enemy", std::string("ai"));
        if (playerControl != "human") return failure("control.player must be \"human\".");
        if (enemyControl != "human" && enemyControl != "ai") return failure("control.enemy must be \"human\" or \"ai\".");
        hotseat_ = enemyControl == "human";
        auto_[0] = auto_[1] = false;
        deploying_player_ = true;
        skirmish_ = skirmish;
        if (!reward_.empty() && !resources_->item(reward_))
            return failure("Unknown encounter reward: " + reward_);
        auto player = make_army(army, true);
        auto enemy = make_army(encounter.at("guards"), false);
        // The commander's battle spells (the adventure snapshot's army_bonus.spells).
        for (const auto& entry : encounter.value("spells", Json::array())) {
            const std::string id = entry.get<std::string>();
            const SpellDef* spell = resources_->spell(id);
            if (!spell) return failure("Unknown spell: " + id);
            if (!spell->battleCast()) return failure("Spell cannot be cast in battle: " + id);
            player.addSpell(spell);
        }
        const std::optional<uint32_t> seed = encounter.contains("seed")
            ? std::optional<uint32_t>(encounter.at("seed").get<uint32_t>()) : std::nullopt;
        // The battlefield: a combat_layouts.json id; "field" (the default) is the open field.
        const std::string layout = encounter.value("layout", std::string("field"));
        const CombatLayout* shape = resources_->combatLayouts().find(layout);
        if (!shape && layout != "field") return failure("Unknown combat layout: " + layout);
        engine_ = std::make_unique<CombatEngine>(std::move(player), std::move(enemy), 6, seed,
                                                 shape ? *shape : CombatLayout::field(), &resources_->abilities());
        const Json works = encounter.value("fieldworks", Json::object());
        barricades_ = std::clamp(works.value("barricade", 0), 0, 3);
        stakes_ = std::clamp(works.value("stakes", 0), 0, 3 - barricades_);
        deploying_ = true;   // every battle opens with deployment (units, and fieldworks if any)
        for (bool side : {true, false}) {   // where each stack stands before anyone deploys
            auto& cells = start_cells_[side ? 0 : 1];
            cells.clear();
            for (const auto& unit : (side ? engine_->playerArmy() : engine_->enemyArmy()).stacks) cells.push_back(unit.pos);
        }
        opening_ = std::clamp(encounter.value("tactics", 0), 0, 3);   // commander's Tactics rank
        // Companion tips: the adventure's "tip_context" ({map, shown}); none without a map.
        const Json tips = encounter.value("tips", Json::object());
        const auto shown = tips.value("shown", std::vector<std::string>{});
        tips_ = CombatTipWatch(&resources_->combatTips(), tips.value("map", std::string{}),
                               {shown.begin(), shown.end()}, *engine_);
        return response();
    } catch (const std::exception& error) {
        engine_.reset();
        return failure(error.what());
    }
}

std::vector<HexCoord> CombatSession::legal_targets() const {
    // Shots, adjacent strikes and (HoMM3) walk-then-strike targets.
    if (!engine_ || engine_->isOver()) return {};
    return engine_->attackableTiles();
}

Json CombatSession::failure(const std::string& error) const {
    return {{"ok", false}, {"error", error}};
}

std::string CombatSession::order_refusal(const std::string& side) const {
    const bool active = engine_->currentTurn().isPlayer;
    if (!side.empty() && side != "player" && side != "enemy") return "Unknown side: " + side;
    if (!hotseat_) {
        if (side == "enemy") return "Fjenden styres af computeren.";
        if (!active) return "Det er fjendens tur.";
    } else if (!side.empty() && (side == "player") != active)
        return active ? "Det er spillerens tur." : "Det er fjendens tur.";
    if (engine_->activeUnit().mad) return "Den flok er gået amok og lytter ikke i denne tur.";
    if (auto_turn()) return engine_->activeUnit().type->name + " stormer frem på egen hånd og lytter ikke til ordrer.";
    return {};
}

std::string CombatSession::deploy_refusal(const std::string& side) const {
    if (!side.empty() && side != "player" && side != "enemy") return "Unknown side: " + side;
    if (!hotseat_) return side == "enemy" ? "Fjenden styres af computeren." : "";
    if (!side.empty() && (side == "player") != deploying_player_)
        return deploying_player_ ? "Det er spillerens opstilling." : "Det er fjendens opstilling.";
    return {};
}

Json CombatSession::set_auto(const std::string& side, bool enabled) {
    if (!engine_) return failure("Der er ingen kamp i gang.");
    if (side != "player" && side != "enemy") return failure("Unknown side: " + side);
    if (side == "enemy" && !hotseat_) return failure("Fjenden styres af computeren.");
    auto_[side == "player" ? 0 : 1] = enabled;
    return {{"ok", true}, {"state", snapshot()}};
}

Json CombatSession::command(const std::string& action, int q, int r, int fq, int fr, const std::string& side) {
    if (!engine_) return failure("Der er ingen kamp i gang.");
    if (awaiting_animation_) return failure("Vent, til det nuværende træk er færdigt.");
    if (engine_->isOver()) return failure("Kampen er allerede slut.");
    if (engine_->hasPendingChoice()) return failure("Vælg først for din figur.");
    const bool deployAction = action == "deploy_done" || action == "remove_fieldwork" || action == "place_unit"
                              || action == "place_barricade" || action == "place_stakes";
    if (!deploying_ && deployAction) return failure("Kampen er allerede begyndt.");
    if (deploying_ && action != "retreat") {
        const HexCoord at{q, r};
        if (const std::string refused = deploy_refusal(side); !refused.empty()) return failure(refused);
        const bool deployer = !hotseat_ || deploying_player_;   // the side deploying now
        if (hotseat_ && !deployAction)
            return failure(std::string("Gør opstillingen færdig først: det er ") + (deployer ? "spillerens" : "fjendens") + " opstilling.");
        if (!deployer && action != "deploy_done" && action != "place_unit")
            return failure("Kun spillerens side bygger forhindringer.");
        if (action == "deploy_done") {
            // Hotseat: the player side deploys, then the enemy side; then the battle begins.
            if (hotseat_ && deploying_player_) deploying_player_ = false;
            else deploying_ = false;
        } else if (action == "place_unit") {
            // The deploying side's stack on (fq, fr) moves to (q, r) in its deployment zone.
            int index = -1;
            const auto& own = (deployer ? engine_->playerArmy() : engine_->enemyArmy()).stacks;
            for (int i = 0; i < static_cast<int>(own.size()); ++i)
                if (!own[i].isDead() && own[i].pos == HexCoord{fq, fr}) index = i;
            if (index < 0) return failure("Vælg en af dine egne flokke at stille op.");
            if (!engine_->placeUnit(deployer, index, at)) return failure("Stil dine flokke på et frit felt i dit opstillingsområde.");
        } else if (action == "remove_fieldwork") {
            if (!engine_->removeFieldwork(at)) return failure("Der står ingen forhindring på det felt.");
        } else if (action == "place_barricade" || action == "place_stakes") {
            const std::string kind = action == "place_barricade" ? "barricade" : "stakes";
            int used = 0;
            for (const auto& work : engine_->fieldworks()) if (work.kind == kind) ++used;
            if (used >= (kind == "barricade" ? barricades_ : stakes_)) return failure("Alle forhindringer af den slags er allerede sat.");
            const ObstacleKind* data = resources_->combatLayouts().kind(kind);
            const bool placed = data ? engine_->placeFieldwork(at, *data) : engine_->placeFieldwork(at, kind == "barricade");
            if (!placed) return failure("Sæt den på et tomt, oplyst felt, og lad en vej stå åben gennem kamppladsen.");
        } else if (fieldwork_stock() > 0) return failure("Sæt dine forhindringer færdigt først.");
        else {
            // Nothing to build: a battle order accepts the placement as it stands
            // (headless sims and auto-battle never need a click). A refused order
            // leaves the deployment open.
            deploying_ = false;
            if (auto_turn()) return response();   // a reckless stack opens: it charges, the order is not given
            Json reply = command(action, q, r, fq, fr, side);
            if (!reply.value("ok", false)) deploying_ = true;
            return reply;
        }
        return response();
    }
    if (opening_ > 0 && action != "retreat") return failure("Giv dine åbningsordrer først (eller spring dem over).");
    const HexCoord cell{q, r};
    if (action == "retreat") {
        // The player side retreats; in a hotseat battle side "enemy" gives the battle up instead.
        if (side == "enemy") {
            if (!hotseat_) return failure("Fjenden styres af computeren.");
            engine_->doEnemyConcede();
        } else engine_->doRetreat();
    } else if (action == "ai") {
        // Hotseat: the AI plays a turn only for a side that asked (set_auto) or a mad stack.
        const bool active = engine_->currentTurn().isPlayer;
        if (hotseat_ && !engine_->activeUnit().mad && !auto_[active ? 0 : 1])
            return failure(std::string("Det er ") + (active ? "spillerens" : "fjendens") + " tur, og autokamp er slået fra for den side.");
        CombatAI::takeTurn(*engine_);
    } else {
        if (const std::string refused = order_refusal(side); !refused.empty()) return failure(refused);
        if (action == "move") {
            if (!engine_->canMoveTo(cell)) return failure("Det felt kan du ikke nå.");
            engine_->doMove(cell);
        } else if (action == "curse") {
            int target = -1;
            const auto& foes = (engine_->currentTurn().isPlayer ? engine_->enemyArmy() : engine_->playerArmy()).stacks;
            for (int i = 0; i < static_cast<int>(foes.size()); ++i)
                if (!foes[i].isDead() && foes[i].pos == cell) target = i;
            // The old name for use_ability("binding_thread", q, r).
            if (!engine_->doCurse(target)) return failure("Bindetråden kræver en fjende inden for fire felter og ingen fjender lige ved siden af.");
        } else if (action == "attack") {
            if (engine_->obstacleAt(cell)) {
                if (!engine_->doAttackObstacle(cell)) return failure("Den forhindring er uden for rækkevidde.");
                return response();
            }
            const auto targets = legal_targets();
            if (std::find(targets.begin(), targets.end(), cell) == targets.end())
                return failure("Den fjende er uden for rækkevidde.");
            engine_->doAttackAt(cell);
        } else if (action == "strike") {
            if (engine_->obstacleAt(cell)) {
                if (!engine_->doAttackObstacleFrom(HexCoord{fq, fr}, cell))
                    return failure("Du kan ikke ramme den forhindring derfra.");
                return response();
            }
            // Move-and-attack from an explicit standing hex (fq, fr).
            const auto& foes = engine_->currentTurn().isPlayer ? engine_->enemyArmy() : engine_->playerArmy();
            int target = -1;
            for (int i = 0; i < static_cast<int>(foes.stacks.size()); ++i)
                if (!foes.stacks[i].isDead() && foes.stacks[i].pos == cell) target = i;
            if (target < 0) return failure("Der står ingen fjende der.");
            if (!engine_->doAttackFrom(HexCoord{fq, fr}, target))
                return failure("Du kan ikke angribe den fjende derfra.");
        } else if (action == "defend") {
            engine_->doDefend();
        } else return failure("Unknown combat action.");
    }
    return response();
}

Json CombatSession::use_ability(const std::string& id, int q, int r, const std::string& side) {
    if (!engine_) return failure("Der er ingen kamp i gang.");
    if (awaiting_animation_) return failure("Vent, til det nuværende træk er færdigt.");
    if (engine_->isOver()) return failure("Kampen er allerede slut.");
    if (engine_->hasPendingChoice()) return failure("Vælg først for din figur.");
    if (deploying_) {
        if (hotseat_) return failure(std::string("Gør opstillingen færdig først: det er ") + (deploying_player_ ? "spillerens" : "fjendens") + " opstilling.");
        if (fieldwork_stock() > 0) return failure("Sæt dine forhindringer færdigt først.");
        deploying_ = false;   // nothing to build: the order accepts the placement as it stands
        if (auto_turn()) return response();
        Json reply = use_ability(id, q, r, side);
        if (!reply.value("ok", false)) deploying_ = true;
        return reply;
    }
    if (opening_ > 0) return failure("Giv dine åbningsordrer først (eller spring dem over).");
    if (const std::string refused = order_refusal(side); !refused.empty()) return failure(refused);
    if (const std::string blocked = engine_->abilityBlocked(id); !blocked.empty()) return failure(blocked);
    if (!engine_->useAbility(id, HexCoord{q, r})) return failure("Det kan den ikke bruges på.");
    return response();
}

std::string CombatSession::spell_refusal(const std::string& id, const std::string& side, bool animating) const {
    if (!engine_) return "Der er ingen kamp i gang.";
    if (animating) return "Vent, til det nuværende træk er færdigt.";
    if (engine_->isOver()) return "Kampen er allerede slut.";
    if (engine_->hasPendingChoice()) return "Vælg først for din figur.";
    if (deploying_) {
        if (hotseat_) return std::string("Gør opstillingen færdig først: det er ") + (deploying_player_ ? "spillerens" : "fjendens") + " opstilling.";
        if (fieldwork_stock() > 0) return "Sæt dine forhindringer færdigt først.";
    }
    if (opening_ > 0) return "Giv dine åbningsordrer først (eller spring dem over).";
    if (const std::string refused = order_refusal(side); !refused.empty()) return refused;
    return engine_->spellBlocked(id);
}

Json CombatSession::cast_spell(const std::string& id, const std::string& side) {
    if (const std::string refused = spell_refusal(id, side, awaiting_animation_); !refused.empty()) return failure(refused);
    if (deploying_) {
        deploying_ = false;   // nothing to build: the cast accepts the placement as it stands
        if (auto_turn()) return response();   // a reckless stack opens: it charges, nothing is cast
    }
    engine_->castSpell(id);
    return response();
}

Json CombatSession::spell_list() const {
    // The player side's commander spells, and whether cast_spell would cast each now.
    Json out = Json::array();
    for (const auto& spell : engine_->spells(true)) {
        const std::string reason = spell_refusal(spell.def->id, "player", false);   // once the reply's animation is done
        Json targets = Json::array();
        const auto& foes = engine_->enemyArmy().stacks;
        for (int i = 0; i < static_cast<int>(foes.size()); ++i)
            if (!foes[i].isDead()) targets.push_back(key(false, i));
        out.push_back({{"id", spell.def->id}, {"name", spell.def->name}, {"description", spell.def->description},
                       {"side", "player"}, {"targeting", spell.def->targeting}, {"damage", spell.def->battleDamage()},
                       {"uses", spell.def->usesPerBattle}, {"uses_left", spell.usesLeft},
                       {"cooldown", spell.def->cooldownRounds}, {"cooldown_left", engine_->spellCooldownLeft(spell)},
                       {"usable", reason.empty()}, {"reason", reason}, {"targets", targets}});
    }
    return out;
}

Json CombatSession::ability_list(const CombatUnit& unit, bool active) const {
    // Every ability the stack carries; for the active stack also whether it can
    // be used now and on which hexes.
    Json out = Json::array();
    for (int i = 0; i < static_cast<int>(unit.abilities.size()); ++i) {
        const AbilityDef& def = *unit.abilities[i];
        Json entry = {{"id", def.id}, {"name", def.name}, {"description", def.description},
                      {"kind", AbilityDef::kindName(def.kind)}, {"targeting", AbilityDef::targetName(def.target)},
                      {"range", def.range}, {"cooldown", def.cooldown}, {"cooldown_left", unit.cooldowns[i]},
                      {"unengaged", def.unengaged}, {"ends_turn", def.endsTurn}};
        int radius = 0;   // of its aura, or of the area a status takes around its target
        for (const auto& e : def.effects) radius = std::max(radius, e.radius);
        entry["radius"] = radius;
        if (def.kind == AbilityDef::Kind::Aura) entry["aura"] = Skirmish::auraJson(def, unit.scLevel);   // what it gives, at this level
        if (active) {
            const std::string blocked = engine_->abilityBlocked(def.id);
            entry["targets"] = Json::array();
            for (const HexCoord& cell : engine_->abilityTargets(def.id)) entry["targets"].push_back(hex(cell));
            entry["usable"] = def.kind == AbilityDef::Kind::Active && blocked.empty() && !entry["targets"].empty();
            entry["reason"] = def.kind != AbilityDef::Kind::Active ? std::string{}
                              : !blocked.empty() ? blocked
                              : entry["targets"].empty() ? std::string("Nothing in range to use it on.") : std::string{};
        }
        out.push_back(std::move(entry));
    }
    return out;
}

Json CombatSession::command_route(const std::string& action, const Json& route, int q, int r, const std::string& side) {
    if (!engine_) return failure("Der er ingen kamp i gang.");
    if (awaiting_animation_) return failure("Vent, til det nuværende træk er færdigt.");
    if (engine_->isOver()) return failure("Kampen er allerede slut.");
    if (deploying_) {
        if (hotseat_) return failure(std::string("Gør opstillingen færdig først: det er ") + (deploying_player_ ? "spillerens" : "fjendens") + " opstilling.");
        if (fieldwork_stock() > 0) return failure("Sæt dine forhindringer færdigt først.");
        deploying_ = false;   // nothing to build: the order accepts the placement as it stands
        if (auto_turn()) return response();   // a reckless stack opens: it charges, the order is not given
        Json reply = command_route(action, route, q, r, side);
        if (!reply.value("ok", false)) deploying_ = true;
        return reply;
    }
    std::vector<HexCoord> path;
    try {
        for (const auto& cell : route) path.push_back({cell.at(0).get<int>(), cell.at(1).get<int>()});
    } catch (const std::exception&) { return failure("A route is a list of [q, r] hexes."); }
    if (action == "opening") {
        if (opening_ == 0) return failure("Der er ingen åbningsordrer at give.");
        std::vector<int> order;
        const auto& own = engine_->playerArmy().stacks;
        for (const HexCoord& cell : path) {
            int index = -1;
            for (int i = 0; i < static_cast<int>(own.size()); ++i)
                if (!own[i].isDead() && own[i].pos == cell) index = i;
            if (index < 0) return failure("Åbningsordrer gives til dine egne flokke.");
            order.push_back(index);
        }
        if (!engine_->setOpeningOrder(order, opening_)) return failure("De åbningsordrer er ikke tilladt.");
        opening_ = 0;
        return response();
    }
    if (opening_ > 0) return failure("Giv dine åbningsordrer først (eller spring dem over).");
    if (const std::string refused = order_refusal(side); !refused.empty()) return failure(refused);
    if (action == "move") {
        if (!engine_->doMoveAlong(path)) return failure("Den vej er spærret eller for lang.");
    } else if (action == "strike" && engine_->obstacleAt(HexCoord{q, r})) {
        if (!engine_->doAttackObstacleAlong(path, HexCoord{q, r})) return failure("Du kan ikke ramme den forhindring ad den vej.");
    } else if (action == "strike") {
        const auto& foes = engine_->currentTurn().isPlayer ? engine_->enemyArmy() : engine_->playerArmy();
        int target = -1;
        for (int i = 0; i < static_cast<int>(foes.stacks.size()); ++i)
            if (!foes.stacks[i].isDead() && foes.stacks[i].pos == HexCoord{q, r}) target = i;
        if (target < 0) return failure("Der står ingen fjende der.");
        if (!engine_->doAttackAlong(path, target)) return failure("Du kan ikke angribe den fjende ad den vej.");
    } else return failure("Unknown route action.");
    return response();
}

bool CombatSession::acknowledge(int64_t ticket) {
    if (!awaiting_animation_ || ticket != ticket_) return false;
    awaiting_animation_ = false;
    return true;
}

Json CombatSession::snapshot() const {
    if (!engine_) return Json::object();
    Json state = {{"result", result_name(engine_->result())}, {"round", engine_->roundNumber()},
        {"ties", {{"this_round", side_name(engine_->tiesGoToPlayer(engine_->roundNumber()))},
                  {"next_round", side_name(engine_->tiesGoToPlayer(engine_->roundNumber() + 1))}}},
        {"units", Json::array()}, {"initiative", Json::array()}, {"reachable", Json::array()},
        {"attackable", Json::array()}, {"survivors", Json::array()}, {"rewards", Json::array()},
        {"fallen", Json::array()}, {"enemy_survivors", Json::array()},
        {"deploying", deploying_}, {"fieldwork_stock", {{"barricade", barricades_}, {"stakes", stakes_}}},
        {"fieldworks", Json::array()},
        {"active", ""}, {"player_turn", false}, {"opening", opening_},
        {"layout", engine_->layoutId()},
        {"width", engine_->map().width()}, {"height", engine_->map().height()},
        {"obstacles", Json::array()}, {"deploy_zone", Json::array()}, {"fieldwork_zone", Json::array()},
        {"first_move", CombatLayout::firstMoveName(engine_->firstMove())},
        {"enemy_first", engine_->firstMove() == CombatLayout::FirstMove::EnemyFirst},
        {"unit_placement", deploying_ && !engine_->isOver() && !engine_->battleStarted()},
        {"control", {{"player", "human"}, {"enemy", hotseat_ ? "human" : "ai"}}}, {"hotseat", hotseat_},
        {"auto", {{"player", auto_[0]}, {"enemy", auto_[1]}}},
        {"deploying_side", deploying_ && !engine_->isOver() ? side_name(!hotseat_ || deploying_player_) : ""},
        {"active_side", ""}, {"actions_side", ""}, {"human_turn", false}, {"ai_turn", false},
        {"conceded", engine_->enemyConceded() ? "enemy" : (engine_->result() == CombatResult::Retreated ? "player" : "")},
        {"skirmish", skirmish_}};
    // A hotseat deployment is veiled: the side deploying sees the other only where
    // it stood before anyone deployed ("hidden": true), and nothing that would
    // give its real placement away (reach, targets, forecasts, threats).
    const bool veiled = hotseat_ && deploying_ && !engine_->isOver();
    const bool deployer = !hotseat_ || deploying_player_;
    for (const auto& work : engine_->fieldworks())
        state["fieldworks"].push_back({{"cell", hex(work.cell)}, {"kind", work.kind}});
    for (const auto& o : engine_->obstacles())
        state["obstacles"].push_back({{"cell", hex(o.cell)}, {"kind", o.kind}, {"hp", o.hp}, {"max_hp", o.maxHp},
                                      {"opaque", o.opaque}, {"fieldwork", o.fieldwork}});
    for (const auto& cell : deployer ? engine_->deployZone() : engine_->enemyZone()) state["deploy_zone"].push_back(hex(cell));
    for (const auto& cell : engine_->fieldworkZone()) state["fieldwork_zone"].push_back(hex(cell));
    for (bool player : {true, false}) {
        const auto& army = player ? engine_->playerArmy() : engine_->enemyArmy();
        for (int index = 0; index < static_cast<int>(army.stacks.size()); ++index) {
            const auto& unit = army.stacks[index];
            const bool hidden = veiled && player != deployer;
            state["units"].push_back({{"key", key(player, index)}, {"id", unit.type->id},
                {"name", unit.type->name}, {"player", player}, {"side", side_name(player)},
                {"cell", hex(hidden ? start_cells_[player ? 0 : 1][index] : unit.pos)}, {"hidden", hidden},
                {"count", unit.count}, {"hp", unit.totalHp()}, {"unit_hp", unit.maxHp()},
                {"companion", unit.isSpecialCharacter}, {"level", unit.scLevel},
                {"sc_class", unit.scClass},
                {"style", resources_->scClass(unit.scClass) ? resources_->scClass(unit.scClass)->style : std::string{}},
                {"aura_radius", unit.type->auraRadius}, {"aura_defense", unit.type->auraDefense},
                {"aura_bonus", unit.auraBonus}, {"aura_attack", unit.auraAttack},
                {"aura_speed", unit.auraSpeed}, {"aura_damage_pct", unit.auraDamagePct},
                {"ability_list", ability_list(unit, false)},
                {"statuses", [&] {
                    Json list = Json::array();
                    for (const auto& st : unit.statuses) {
                        const AbilityDef* def = resources_->abilities().find(st.id);
                        list.push_back({{"id", st.id}, {"name", def ? def->name : st.id}, {"turns", st.turns},
                                        {"attack", st.mods.attack}, {"defense", st.mods.defense}, {"speed", st.mods.speed},
                                        {"move", st.mods.move}, {"damage_pct", st.mods.damagePct}});
                    }
                    return list;
                }()},
                {"bodyguard", [&] {
                    const int guard = CombatEngine::bodyguardFor(army.stacks, index);
                    return guard >= 0 ? key(player, guard) : std::string{};
                }()},
                {"hp_left", unit.hpLeft}, {"shots", unit.shotsLeft}, {"shots_max", unit.type->shots},
                {"ranged", unit.type->isRanged()},
                {"engaged", unit.type->isRanged() && !unit.isDead() && engine_->isEngaged(unit)},
                {"readied_shot", CombatEngine::hasReadiedShot(unit)},
                {"attack", unit.effectiveAttack()}, {"defense", unit.effectiveDefense()},
                {"min_damage", unit.type->minDamage + unit.damageBonus},
                {"max_damage", unit.type->maxDamage + unit.damageBonus},
                {"weakened_turns", unit.curseTurns()}, {"bound_turns", unit.slowedTurns()}, {"curse_slows", unit.curseSlows()}, {"move", unit.effectiveMove()}, {"abilities", unit.type->abilities},
                {"retaliated", unit.hasRetaliated},
                {"speed", unit.effectiveSpeed()}, {"initiative_roll", unit.initiativeRoll},
                {"initiative_score", unit.initiativeScore()}, {"defending", unit.isDefending},
                {"bitten", unit.bitten}, {"mad", unit.mad}, {"reckless", unit.type->isReckless()}});
            if (player && unit.isSpecialCharacter) {
                if (unit.isDead()) state["fallen"].push_back(unit.scId);
                else {
                    // Enemies that can reach this companion on their next turn.
                    Json threats = Json::array();
                    if (!engine_->isOver() && !veiled)
                        for (int foe : engine_->threatsTo(true, index)) threats.push_back(key(false, foe));
                    state["units"].back()["threats"] = threats;
                }
            } else if (!unit.isDead()) {
                state[player ? "survivors" : "enemy_survivors"].push_back({{"id", unit.type->id}, {"count", unit.count}, {"bitten", unit.bitten}});
                // Hotseat: the enemy side's characters are someone's to keep alive too.
                if (hotseat_ && unit.isSpecialCharacter && !engine_->isOver() && !veiled) {
                    Json threats = Json::array();
                    for (int foe : engine_->threatsTo(false, index)) threats.push_back(key(true, foe));
                    state["units"].back()["threats"] = threats;
                }
            }
        }
    }
    if (!engine_->isOver()) {
        const auto& turn = engine_->currentTurn();
        state["active"] = key(turn.isPlayer, turn.stackIndex);
        // A mad stack's turn is played by the AI ("ai"), whichever side it is on.
        state["mad_turn"] = engine_->activeUnit().mad;
        // A reckless stack of the player's is played by the session itself (see response()).
        // (with two humans, of either side's)
        state["auto_turn"] = human(turn.isPlayer) && engine_->activeUnit().type->isReckless();
        state["player_turn"] = turn.isPlayer && !engine_->activeUnit().mad && !engine_->activeUnit().type->isReckless();
        // Whose turn it is, and whose the legal actions below are (reachable, attackable,
        // active_abilities, previews: always the active stack's). human_turn: that side's
        // human orders it now; ai_turn: "ai" plays it (an AI side, a side on auto-battle, a mad stack).
        const bool ordered = human(turn.isPlayer) && !engine_->activeUnit().mad && !engine_->activeUnit().type->isReckless();
        state["active_side"] = side_name(turn.isPlayer);
        state["actions_side"] = side_name(turn.isPlayer);
        state["human_turn"] = ordered && !deploying_;
        state["ai_turn"] = !deploying_ && !state["auto_turn"].get<bool>() && (!ordered || auto_[turn.isPlayer ? 0 : 1]);
        state["reaction_fire"] = Json::array();   // hexes whose approach draws enemy shots
        state["curse_targets"] = Json::array();
        state["curse_range"] = Json::array();
        state["active_abilities"] = Json::array();
        state["attackable_obstacles"] = Json::array();
        state["obstacle_previews"] = Json::array();
        state["previews"] = Json::array();
        for (auto cell : veiled ? std::vector<HexCoord>{} : engine_->reachableTiles()) {
            state["reachable"].push_back(hex(cell));
            Json shots = reactions(cell);
            if (!shots.empty()) state["reaction_fire"].push_back({{"cell", hex(cell)}, {"shots", shots}});
        }
        const auto& actor = engine_->activeUnit();
        // What the active stack can do beyond moving and striking (use_ability).
        if (!veiled) state["active_abilities"] = ability_list(actor, true);
        for (auto& entry : state["active_abilities"]) entry["side"] = side_name(turn.isPlayer);
        // Binding Thread under its old keys, until the client reads active_abilities.
        if (const int thread = actor.abilityIndex("binding_thread"); thread >= 0 && !engine_->isEngaged(actor) && !veiled) {
            const int range = actor.abilities[thread]->range;
            for (const auto& cell : engine_->map().allHexes())
                if (range == 0 || actor.pos.distanceTo(cell) <= range) state["curse_range"].push_back(hex(cell));
            for (const HexCoord& cell : engine_->abilityTargets("binding_thread")) state["curse_targets"].push_back(hex(cell));
        }
        if (!veiled) for (auto cell : legal_targets()) state["attackable"].push_back(hex(cell));
        // Obstacles it can break this turn (attack / strike on their hex).
        for (auto cell : veiled ? std::vector<HexCoord>{} : engine_->attackableObstacles()) {
            state["attackable"].push_back(hex(cell));
            state["attackable_obstacles"].push_back(hex(cell));
            state["obstacle_previews"].push_back(obstacle_preview(cell));
        }
        int index = 0;
        for (const auto& slot : engine_->turnOrder()) {
            const auto& unit = (slot.isPlayer ? engine_->playerArmy() : engine_->enemyArmy()).stacks[slot.stackIndex];
            if (!unit.isDead()) state["initiative"].push_back({{"key", key(slot.isPlayer, slot.stackIndex)},
                {"acted", index < engine_->turnIndex()}});
            ++index;
        }
        state["next_round"] = next_round();
        if (!veiled) state["previews"] = previews();
        for (auto& entry : state["previews"]) entry["side"] = side_name(turn.isPlayer);
    }
    state["spells"] = spell_list();
    state["battle"] = battle();
    state["battle"]["tips"] = tips_.shownHere();   // resolve_encounter remembers them for the campaign
    state["tip"] = tip_;
    state["exchanges"] = exchanges_;
    if (engine_->result() == CombatResult::PlayerWon && !reward_.empty()) {
        const auto* item = resources_->item(reward_);
        state["rewards"].push_back({{"id", item->id}, {"name", item->name}, {"description", item->description}});
    }
    return state;
}

Json CombatSession::battle() const {
    // The result screen's record (BattleStats): damage is hit points taken.
    const BattleStats& stats = engine_->stats();
    auto unit = [&](bool player, int index) -> const CombatUnit& {
        return (player ? engine_->playerArmy() : engine_->enemyArmy()).stacks[index];
    };
    auto losses = [&](bool player) {
        Json out = Json::array();
        for (const auto& loss : engine_->losses(player))
            out.push_back({{"id", loss.unitId}, {"name", resources_->unit(loss.unitId) ? resources_->unit(loss.unitId)->name : loss.unitId},
                           {"count", loss.count}, {"companion", loss.companion}});
        return out;
    };
    Json perStack = Json::array();
    for (bool player : {true, false}) {
        const auto& rows = player ? stats.player : stats.enemy;
        for (int i = 0; i < static_cast<int>(rows.size()); ++i) {
            const CombatUnit& u = unit(player, i);
            perStack.push_back({{"key", key(player, i)}, {"id", u.type->id}, {"name", u.type->name},
                                {"side", player ? "player" : "enemy"}, {"start", rows[i].startCount},
                                {"lost", rows[i].startCount - std::max(0, u.count)},
                                {"damage", rows[i].damage}, {"kills", rows[i].kills}, {"biggest_hit", rows[i].biggestHit}});
        }
    }
    Json maxHit = {{"amount", 0}, {"unit", ""}, {"name", ""}, {"key", ""}, {"side", ""}};
    if (stats.maxHit.stackIndex >= 0) {
        const CombatUnit& u = unit(stats.maxHit.isPlayer, stats.maxHit.stackIndex);
        maxHit = {{"amount", stats.maxHit.amount}, {"unit", u.type->id}, {"name", u.type->name},
                  {"key", key(stats.maxHit.isPlayer, stats.maxHit.stackIndex)},
                  {"side", stats.maxHit.isPlayer ? "player" : "enemy"}};
    }
    // What each side brought and lost, for a result screen: stacks = troop stacks,
    // characters = special characters; a stack is lost when its last troop falls.
    auto side = [&](bool player) {
        const auto& rows = player ? stats.player : stats.enemy;
        int stacks = 0, stacksLost = 0, characters = 0, charactersFallen = 0, troops = 0, troopsLost = 0;
        Json fallen = Json::array();
        for (int i = 0; i < static_cast<int>(rows.size()); ++i) {
            const CombatUnit& u = unit(player, i);
            if (u.isSpecialCharacter) {
                ++characters;
                if (u.isDead()) { ++charactersFallen; fallen.push_back(u.type->name); }
            } else {
                ++stacks;
                stacksLost += u.isDead();
                troops += rows[i].startCount;
                troopsLost += rows[i].startCount - std::max(0, u.count);
            }
        }
        return Json{{"stacks", stacks}, {"stacks_lost", stacksLost}, {"characters", characters},
                    {"characters_fallen", charactersFallen}, {"fallen", fallen}, {"troops", troops}, {"troops_lost", troopsLost}};
    };
    return {{"result", result_name(engine_->result())},
            {"winner", engine_->result() == CombatResult::Ongoing ? "" : side_name(engine_->result() == CombatResult::PlayerWon)},
            {"sides", {{"player", side(true)}, {"enemy", side(false)}}},
            {"losses", {{"player", losses(true)}, {"enemy", losses(false)}}},
            {"total_damage", {{"player", stats.playerDamage}, {"enemy", stats.enemyDamage}}},
            {"max_hit", maxHit}, {"per_stack", perStack}};
}

Json CombatSession::next_round() const {
    // Same battle rolls as round one; Marshal overrides expire after that round.
    struct Slot { bool player; int index; int speed; };
    std::vector<Slot> order;
    for (bool player : {true, false}) {
        const auto& army = player ? engine_->playerArmy() : engine_->enemyArmy();
        for (int i = 0; i < static_cast<int>(army.stacks.size()); ++i)
            if (!army.stacks[i].isDead()) order.push_back({player, i, army.stacks[i].initiativeScore()});
    }
    const bool playerTies = engine_->tiesGoToPlayer(engine_->roundNumber() + 1);
    std::stable_sort(order.begin(), order.end(), [&](const Slot& a, const Slot& b) {
        if (a.speed != b.speed) return a.speed > b.speed;
        return a.player != b.player && a.player == playerTies;
    });
    Json out = Json::array();
    for (const auto& slot : order) out.push_back(key(slot.player, slot.index));
    return out;
}

Json CombatSession::previews() const {
    // Hover forecast for every stack the active unit may attack this turn.
    // Each entry lists every standing hex it could strike from ("options",
    // each with its walk path and exact forecast — pinning depends on the
    // hex) and the one a plain "attack" order would pick ("best").
    Json out = Json::array();
    const auto& turn = engine_->currentTurn();
    const auto& actor = engine_->activeUnit();
    const auto& enemies = actor.isPlayer ? engine_->enemyArmy() : engine_->playerArmy();
    auto forecast = [](const AttackPreview& p) {
        return Json{{"ranged", p.ranged}, {"pinned", p.pinned}, {"blocked", p.blocked},
            {"guarded", p.guarded}, {"guard_min", p.guardDamage.min}, {"guard_max", p.guardDamage.max},
            {"retaliation_guarded", p.retaliationGuarded},
            {"damage_min", p.damage.min}, {"damage_max", p.damage.max},
            {"kills_min", p.killsMin}, {"kills_max", p.killsMax},
            {"retaliation", p.retaliation},
            {"retaliation_min", p.retaliationDamage.min}, {"retaliation_max", p.retaliationDamage.max},
            {"retaliation_kills_min", p.retKillsMin}, {"retaliation_kills_max", p.retKillsMax}};
    };
    for (int i = 0; i < static_cast<int>(enemies.stacks.size()); ++i) {
        if (!engine_->canAttack(i)) continue;
        const HexCoord best = engine_->bestAttackHex(i);
        Json entry = forecast(engine_->previewAttack(i, best));
        entry["key"] = key(!actor.isPlayer, i);
        entry["cell"] = hex(enemies.stacks[i].pos);
        entry["best"] = hex(best);
        entry["options"] = Json::array();
        std::vector<HexCoord> spots = engine_->attackHexesFor(i);
        if (spots.empty()) spots.push_back(actor.pos);   // a shot from where it stands
        for (const HexCoord& from : spots) {
            const AttackPreview p = engine_->previewAttackUnchecked(i, from);
            if (!p.valid) continue;
            Json option = forecast(p);
            option["from"] = hex(from);
            option["path"] = from == actor.pos ? Json::array()
                : movement_path(actor.pos, from, turn.isPlayer, turn.stackIndex);
            option["reactions"] = from == actor.pos ? Json::array() : reactions(from);
            entry["options"].push_back(std::move(option));
        }
        out.push_back(std::move(entry));
    }
    return out;
}

Json CombatSession::obstacle_preview(HexCoord cell) const {
    // Like previews(): where the active stack could stand to strike the
    // obstacle (each with its walk path; "best" = what "attack" picks, the
    // shortest walk), or a shot from where it stands; and the damage range.
    const auto& turn = engine_->currentTurn();
    const auto& actor = engine_->activeUnit();
    const bool ranged = engine_->canShoot(actor) && actor.pos.distanceTo(cell) > 1;
    const DamageRange damage = CombatEngine::obstacleDamage(actor, !ranged);
    Json entry = {{"cell", hex(cell)}, {"ranged", ranged}, {"damage_min", damage.min}, {"damage_max", damage.max},
                  {"options", Json::array()}};
    std::vector<HexCoord> spots = engine_->obstacleAttackHexes(cell);
    if (spots.empty()) spots.push_back(actor.pos);   // a shot from where it stands
    size_t shortest = SIZE_MAX;
    for (const HexCoord& from : spots) {
        const Json path = from == actor.pos ? Json::array() : movement_path(actor.pos, from, turn.isPlayer, turn.stackIndex);
        entry["options"].push_back({{"from", hex(from)}, {"path", path},
                                    {"reactions", from == actor.pos ? Json::array() : reactions(from)}});
        if (path.size() < shortest) { shortest = path.size(); entry["best"] = hex(from); }
    }
    return entry;
}

Json CombatSession::reactions(HexCoord to) const {
    Json out = Json::array();
    const bool player = engine_->activeUnit().isPlayer;
    for (const auto& r : engine_->reactionsTo(to))
        out.push_back({{"key", key(!player, r.shooter)}, {"damage_min", r.damage.min},
                       {"damage_max", r.damage.max}, {"blocked", r.blocked}, {"opportunity", r.opportunity}});
    return out;
}

Json CombatSession::movement_path(HexCoord from, HexCoord to, bool player, int index) const {
    std::unordered_set<HexCoord> occupied;
    for (const auto& o : engine_->obstacles()) occupied.insert(o.cell);
    for (bool side : {true, false}) {
        const auto& army = side ? engine_->playerArmy() : engine_->enemyArmy();
        for (int i = 0; i < static_cast<int>(army.stacks.size()); ++i)
            if (!(side == player && i == index) && !army.stacks[i].isDead()) occupied.insert(army.stacks[i].pos);
    }
    std::queue<HexCoord> queue;
    std::unordered_map<HexCoord, HexCoord> previous;
    queue.push(from);
    previous[from] = from;
    while (!queue.empty()) {
        const auto current = queue.front(); queue.pop();
        if (current == to) break;
        for (int dir = 0; dir < 6; ++dir) {
            const auto next = current.neighbor(dir);
            if (!engine_->map().inBounds(next) || occupied.count(next) || previous.count(next)) continue;
            previous[next] = current;
            queue.push(next);
        }
    }
    if (!previous.count(to)) throw std::runtime_error("Combat movement has no traversable animation path.");
    std::vector<HexCoord> reversed;
    for (auto cell = to; cell != from; cell = previous.at(cell)) reversed.push_back(cell);
    Json path = Json::array();
    for (auto it = reversed.rbegin(); it != reversed.rend(); ++it) path.push_back(hex(*it));
    return path;
}

bool CombatSession::auto_turn() const {
    return engine_ && !engine_->isOver() && !deploying_ && opening_ == 0 && !engine_->hasPendingChoice()
        && human(engine_->currentTurn().isPlayer) && engine_->activeUnit().type->isReckless();
}

Json CombatSession::response() {
    static const char* names[] = {"move", "attack", "damage", "death", "defend", "end", "xp", "level", "ability", "choice",
                                  "bitten", "madness", "obstacle_attack", "obstacle_damage",
                                  "status", "obstacle_placed", "obstacle_cleared", "shove", "spell"};
    Json events = Json::array();
    // Each action's events are read right after it (paths and shots follow the
    // field as it stands then); `automatic` marks a turn the session played itself.
    auto drain = [&](bool automatic) {
        for (const auto& event : engine_->drainEvents()) {
            Json item = {{"type", names[static_cast<int>(event.type)]}, {"unit", key(event.isPlayer, event.stackIndex)},
                {"target", key(event.targetIsPlayer, event.targetIndex)}, {"damage", event.damage},
                {"retaliation", event.isRetaliation}, {"flanked", event.wasFlanked},
                {"blocked", event.blockedShot}, {"bodyguard", event.bodyguard}, {"reaction", event.isReaction}, {"opportunity", event.isOpportunity},
                {"from", hex(event.from)}, {"to", hex(event.to)},
                {"roll", event.curseRoll}, {"slows", event.curseSlows}, {"kills", event.kills}, {"remaining", event.remaining},
                {"auto", automatic}};
            if (event.type == CombatEvent::Type::UnitAttacked) {
                // Attacks never move anyone, so the current positions tell shots from strikes.
                const auto& actor = (event.isPlayer ? engine_->playerArmy() : engine_->enemyArmy()).stacks[event.stackIndex];
                const auto& target = (event.targetIsPlayer ? engine_->playerArmy() : engine_->enemyArmy()).stacks[event.targetIndex];
                item["ranged"] = event.isReaction
                    || (!event.isRetaliation && actor.type->isRanged() && actor.pos.distanceTo(target.pos) > 1);
            }
            if (event.type == CombatEvent::Type::ObstacleAttacked) item["ranged"] = event.ranged;
            if (!event.spellId.empty()) {   // the cast, and the damage it did
                const SpellDef* spell = resources_->spell(event.spellId);
                item["spell"] = event.spellId;
                item["spell_name"] = spell ? spell->name : event.spellId;
                if (event.type == CombatEvent::Type::SpellCast) item["cooldown"] = spell ? spell->cooldownRounds : 0;
            }
            if (event.type == CombatEvent::Type::SpellCast) {
                item["unit"] = "";
                item["target"] = "";
                item["side"] = side_name(event.isPlayer);
                item["hits"] = Json::array();
                for (const auto& hit : event.hits)
                    item["hits"].push_back({{"unit", key(hit.isPlayer, hit.stackIndex)}, {"cell", hex(hit.pos)}, {"damage", hit.damage},
                                            {"kills", hit.kills}, {"remaining", hit.remaining}, {"died", hit.died}});
            }
            if (!event.abilityId.empty()) {
                const AbilityDef* def = resources_->abilities().find(event.abilityId);
                item["ability"] = event.abilityId;
                item["ability_name"] = def ? def->name : event.abilityId;
            }
            switch (event.type) {
            case CombatEvent::Type::AbilityUsed:
                item["cell"] = hex(event.to);
                item["success"] = event.success;
                if (event.targetIndex < 0) item["target"] = "";
                // Binding Thread keeps the event name the client already animates.
                if (event.abilityId == "binding_thread") item["type"] = "curse";
                break;
            case CombatEvent::Type::StatusApplied:
                item["turns"] = event.turns;
                item["target"] = "";
                break;
            case CombatEvent::Type::ObstaclePlaced:
            case CombatEvent::Type::ObstacleCleared:
                item["cell"] = hex(event.to);
                item["kind"] = event.obstacleKind;
                item["hp"] = event.remaining;
                item["target"] = "";
                break;
            case CombatEvent::Type::UnitShoved:
                item["pull"] = event.pull;
                item["stopped_short"] = event.stoppedShort;
                item["target"] = "";
                item["path"] = Json::array();
                for (const auto& cell : event.path) item["path"].push_back(hex(cell));
                break;
            default: break;
            }
            if (event.type == CombatEvent::Type::ObstacleAttacked || event.type == CombatEvent::Type::ObstacleDamaged) {
                item["cell"] = hex(event.to);   // the obstacle's hex
                item["target"] = "";
            }
            if (event.type == CombatEvent::Type::UnitMoved) {
                if (!event.path.empty()) {
                    item["path"] = Json::array();
                    for (const auto& cell : event.path) item["path"].push_back(hex(cell));
                } else item["path"] = movement_path(event.from, event.to, event.isPlayer, event.stackIndex);
            }
            events.push_back(std::move(item));
        }
    };
    // A tip is due after the action that made it so; "after_event" = how many of
    // this reply's events come before it.
    exchanges_ = Json::array();
    auto listen = [&] {
        if ((deploying_ && fieldwork_stock() > 0) || opening_ != 0) return;
        const CombatTip* tip = tips_.check(*engine_);
        if (!tip) return;
        Json reply = Json::array(), lines = Json::array();
        for (size_t i = 0; i < tips_.lines().size(); ++i) {
            const auto& line = tips_.lines()[i];
            lines.push_back({{"speaker", line.speaker}, {"text", line.text}});
            if (i > 0) reply.push_back(lines.back());
        }
        exchanges_.push_back({{"id", tip->id}, {"speaker", tip->speaker}, {"text", tip->text}, {"reply", reply},
                              {"lines", lines}, {"after_event", events.size()}});
    };
    drain(false);
    listen();
    // A reckless stack of the player's charges on its own turn: the session plays it
    // (CombatAI), so the client and headless runs agree. Bounded: a turn always passes.
    for (int n = 0; n < 16 && auto_turn(); ++n) {
        CombatAI::takeTurn(*engine_);
        drain(true);
        listen();
    }
    tip_ = exchanges_.empty() ? Json(nullptr) : exchanges_[0];   // a tip shows in the reply of the action that made it due
    awaiting_animation_ = true;
    return {{"ok", true}, {"ticket", ++ticket_}, {"state", snapshot()}, {"events", events}};
}
