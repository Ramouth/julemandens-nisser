#include "Ability.h"
#include "CombatUnit.h"
#include <nlohmann/json.hpp>
#include <algorithm>
#include <tuple>

using json = nlohmann::json;

// ── StatPool ──────────────────────────────────────────────────────────────────

void StatPool::add(const StatMods& m) {
    auto take = [](int& hi, int& lo, int v) { hi = std::max(hi, v); lo = std::min(lo, v); };
    take(best.attack, worst.attack, m.attack);
    take(best.defense, worst.defense, m.defense);
    take(best.speed, worst.speed, m.speed);
    take(best.move, worst.move, m.move);
    take(best.damagePct, worst.damagePct, m.damagePct);
}

StatMods StatPool::total() const {
    return {best.attack + worst.attack, best.defense + worst.defense, best.speed + worst.speed,
            best.move + worst.move, best.damagePct + worst.damagePct};
}

// ── AbilityDef / AbilityBook ──────────────────────────────────────────────────

const char* AbilityDef::kindName(Kind k) {
    switch (k) {
    case Kind::Passive: return "passive";
    case Kind::Aura:    return "aura";
    default:            return "active";
    }
}

const char* AbilityDef::targetName(Target t) {
    switch (t) {
    case Target::Self:     return "self";
    case Target::Enemy:    return "enemy";
    case Target::Friend:   return "friend";
    case Target::EmptyHex: return "empty_hex";
    case Target::Obstacle: return "obstacle";
    default:               return "none";
    }
}

const AbilityDef* AbilityBook::find(const std::string& id) const {
    auto it = m_defs.find(id);
    return it != m_defs.end() ? &it->second : nullptr;
}

bool AbilityBook::add(AbilityDef def, bool replace) {
    auto it = m_defs.find(def.id);
    if (it != m_defs.end()) {
        if (!replace) return false;
        it->second = std::move(def);   // same node: pointers to it stay valid
        return true;
    }
    const std::string id = def.id;
    m_defs.emplace(id, std::move(def));
    return true;
}

namespace {
// The two abilities units.json named by tag before abilities were data. The
// numbers are the ones CombatEngine used to hard-code; data/abilities.json
// redefines either by id.
const char* kBuiltinAbilities = R"json({"abilities": [
  {"id": "binding_thread", "name": "Binding Thread",
   "description": "On a 3+ the enemy deals a quarter less damage for two turns; from level 3 it is slowed as well.",
   "kind": "active", "targeting": "enemy", "range": 4, "unengaged": true,
   "roll": {"die": 6, "success": 3},
   "effects": [{"type": "status", "rounds": 2, "damage_pct": -25},
               {"type": "status", "rounds": 2, "speed": -2, "move": -2, "min_level": 3}]},
  {"id": "opportunity_strike", "name": "Opportunity Strike",
   "description": "Once per round, strikes an enemy that steps out of reach.",
   "kind": "passive", "effects": [{"type": "opportunity_strike"}]}
]})json";
}

const AbilityBook& AbilityBook::builtin() {
    static const AbilityBook book = [] {
        AbilityBook b;
        parseAbilities(kBuiltinAbilities, "built-in abilities", nullptr, b);
        return b;
    }();
    return book;
}

const AbilityDef* AbilityBook::unitAura(int radius, int defense) {
    static std::map<std::pair<int, int>, AbilityDef> cache;
    auto it = cache.find({radius, defense});
    if (it == cache.end()) {
        AbilityDef def;
        def.id = "unit_aura";
        def.name = "Aura";
        def.description = "Friendly stacks within " + std::to_string(radius) + " gain " + std::to_string(defense) + " defence.";
        def.kind = AbilityDef::Kind::Aura;
        AbilityEffect e;
        e.type = AbilityEffect::Type::Aura;
        e.radius = radius;
        e.mods.defense = defense;
        def.effects.push_back(e);
        it = cache.emplace(std::make_pair(radius, defense), std::move(def)).first;
    }
    return &it->second;
}

// ── Parsing ───────────────────────────────────────────────────────────────────

namespace {

// Thrown with the path of the offending field; the caller prefixes file and entry.
struct Bad { std::string what; };

int intField(const json& j, const char* key, int fallback, const std::string& at) {
    if (!j.contains(key)) return fallback;
    if (!j.at(key).is_number_integer()) throw Bad{at + key + ": must be a whole number"};
    return j.at(key).get<int>();
}

bool boolField(const json& j, const char* key, bool fallback, const std::string& at) {
    if (!j.contains(key)) return fallback;
    if (!j.at(key).is_boolean()) throw Bad{at + key + ": must be true or false"};
    return j.at(key).get<bool>();
}

std::string textField(const json& j, const char* key, const std::string& at, bool required = false) {
    if (!j.contains(key)) {
        if (required) throw Bad{at + key + ": is missing"};
        return {};
    }
    if (!j.at(key).is_string()) throw Bad{at + key + ": must be text"};
    return j.at(key).get<std::string>();
}

StatMods modsFrom(const json& j, const std::string& at, bool allowMove) {
    StatMods m;
    m.attack    = intField(j, "attack", 0, at);
    m.defense   = intField(j, "defense", 0, at);
    m.speed     = intField(j, "speed", 0, at);
    m.damagePct = intField(j, "damage_pct", 0, at);
    if (allowMove) m.move = intField(j, "move", 0, at);
    else if (j.contains("move")) throw Bad{at + "move: an aura cannot change movement"};
    if (!m.any()) throw Bad{at + "needs at least one of attack, defense, speed, damage_pct" + (allowMove ? ", move" : "")};
    if (m.damagePct <= -100) throw Bad{at + "damage_pct: must be above -100"};
    return m;
}

AbilityEffect effectFrom(const json& j, const AbilityDef& def, const std::map<std::string, ObstacleKind>* kinds,
                         const std::string& at) {
    using T = AbilityDef::Target;
    if (!j.is_object()) throw Bad{at.substr(0, at.size() - 1) + ": must be an object"};
    AbilityEffect e;
    const std::string type = textField(j, "type", at, true);
    e.minLevel = intField(j, "min_level", 1, at);
    if (e.minLevel < 1) throw Bad{at + "min_level: must be 1 or more"};
    auto needKind = [&](AbilityDef::Kind k) {
        if (def.kind != k) throw Bad{at + "type: '" + type + "' needs kind " + AbilityDef::kindName(k)};
    };
    auto affects = [&](bool required) {
        const std::string who = textField(j, "affects", at, required);
        if (who.empty() || who == "friends") return false;
        if (who == "foes") return true;
        throw Bad{at + "affects: must be friends or foes"};
    };
    if (type == "aura") {
        needKind(AbilityDef::Kind::Aura);
        e.type = AbilityEffect::Type::Aura;
        e.radius = intField(j, "radius", 0, at);
        if (e.radius < 1) throw Bad{at + "radius: must be 1 or more"};
        e.foes = affects(false);
        e.mods = modsFrom(j, at, false);
    } else if (type == "status") {
        needKind(AbilityDef::Kind::Active);
        e.type = AbilityEffect::Type::Status;
        e.rounds = intField(j, "rounds", 0, at);
        if (e.rounds < 1) throw Bad{at + "rounds: must be 1 or more"};
        e.radius = intField(j, "radius", 0, at);
        if (e.radius < 0) throw Bad{at + "radius: must be 0 or more"};
        e.mods = modsFrom(j, at, true);
        if (def.target == T::None) {
            e.foes = affects(true);
            if (e.radius < 1) throw Bad{at + "radius: targeting none needs a radius of 1 or more"};
        } else if (def.target == T::EmptyHex || def.target == T::Obstacle)
            throw Bad{at + "type: a status needs targeting enemy, friend, self or none"};
        else if (j.contains("affects"))
            throw Bad{at + "affects: only with targeting none (the target decides the side)"};
    } else if (type == "place_obstacle") {
        needKind(AbilityDef::Kind::Active);
        if (def.target != T::EmptyHex) throw Bad{at + "type: place_obstacle needs targeting empty_hex"};
        e.type = AbilityEffect::Type::PlaceObstacle;
        e.obstacle = textField(j, "obstacle", at, true);
        e.hp = intField(j, "hp", 0, at);
        e.opaque = boolField(j, "opaque", true, at);
        if (kinds) {
            auto it = kinds->find(e.obstacle);
            if (it != kinds->end()) {
                if (e.hp <= 0) e.hp = it->second.hp;
                if (!j.contains("opaque")) e.opaque = it->second.opaque;
            } else if (e.hp <= 0) throw Bad{at + "obstacle: unknown obstacle kind '" + e.obstacle + "' (or give hp)"};
        }
        if (e.hp <= 0) throw Bad{at + "hp: must be 1 or more (an obstacle that cannot be broken could seal the field)"};
        const std::string shape = j.contains("shape") ? textField(j, "shape", at) : "single";
        if (shape == "single") e.shape = AbilityEffect::Shape::Single;
        else if (shape == "line") e.shape = AbilityEffect::Shape::Line;
        else throw Bad{at + "shape: must be single or line"};
        e.length = intField(j, "length", e.shape == AbilityEffect::Shape::Line ? 0 : 1, at);
        if (e.length < 1) throw Bad{at + "length: must be 1 or more"};
        if (e.shape == AbilityEffect::Shape::Single && e.length != 1) throw Bad{at + "length: only with shape line"};
    } else if (type == "clear_obstacle") {
        needKind(AbilityDef::Kind::Active);
        if (def.target != T::Obstacle) throw Bad{at + "type: clear_obstacle needs targeting obstacle"};
        e.type = AbilityEffect::Type::ClearObstacle;
    } else if (type == "push" || type == "pull") {
        needKind(AbilityDef::Kind::Active);
        if (def.target != T::Enemy && def.target != T::Friend)
            throw Bad{at + "type: " + type + " needs targeting enemy or friend"};
        e.type = type == "push" ? AbilityEffect::Type::Push : AbilityEffect::Type::Pull;
        e.distance = intField(j, "distance", 0, at);
        if (e.distance < 1) throw Bad{at + "distance: must be 1 or more"};
    } else if (type == "opportunity_strike") {
        needKind(AbilityDef::Kind::Passive);
        e.type = AbilityEffect::Type::OpportunityStrike;
    } else throw Bad{at + "type: unknown effect '" + type + "'"};
    return e;
}

AbilityDef abilityFrom(const json& j, const std::map<std::string, ObstacleKind>* kinds) {
    using T = AbilityDef::Target;
    AbilityDef def;
    def.id = textField(j, "id", "", true);
    def.name = textField(j, "name", "", true);
    def.description = textField(j, "description", "");
    const std::string kind = textField(j, "kind", "", true);
    if (kind == "active")       def.kind = AbilityDef::Kind::Active;
    else if (kind == "passive") def.kind = AbilityDef::Kind::Passive;
    else if (kind == "aura")    def.kind = AbilityDef::Kind::Aura;
    else throw Bad{"kind: must be active, passive or aura"};
    if (def.kind == AbilityDef::Kind::Active) {
        const std::string target = textField(j, "targeting", "", true);
        if (target == "enemy")          def.target = T::Enemy;
        else if (target == "friend")    def.target = T::Friend;
        else if (target == "empty_hex") def.target = T::EmptyHex;
        else if (target == "obstacle")  def.target = T::Obstacle;
        else if (target == "self")      def.target = T::Self;
        else if (target == "none")      def.target = T::None;
        else throw Bad{"targeting: must be enemy, friend, empty_hex, obstacle, self or none"};
        def.range = intField(j, "range", 0, "");
        def.cooldown = intField(j, "cooldown", 0, "");
        if (def.range < 0) throw Bad{"range: must be 0 or more"};
        if (def.cooldown < 0) throw Bad{"cooldown: must be 0 or more"};
        def.unengaged = boolField(j, "unengaged", false, "");
        def.endsTurn = boolField(j, "ends_turn", true, "");
        if (j.contains("roll")) {
            if (!j.at("roll").is_object()) throw Bad{"roll: must be {die, success}"};
            def.rollDie = intField(j.at("roll"), "die", 0, "roll.");
            def.rollSuccess = intField(j.at("roll"), "success", 0, "roll.");
            if (def.rollDie < 2) throw Bad{"roll.die: must be 2 or more"};
            if (def.rollSuccess < 1 || def.rollSuccess > def.rollDie) throw Bad{"roll.success: must be between 1 and the die"};
        }
    } else {
        for (const char* key : {"targeting", "range", "cooldown", "unengaged", "ends_turn", "roll"})
            if (j.contains(key)) throw Bad{std::string(key) + ": only an active ability has this"};
    }
    if (!j.contains("effects") || !j.at("effects").is_array() || j.at("effects").empty())
        throw Bad{"effects: needs at least one effect"};
    int n = 0;
    for (const auto& e : j.at("effects"))
        def.effects.push_back(effectFrom(e, def, kinds, "effects[" + std::to_string(n++) + "]."));
    return def;
}

// "file: list[i] 'id': " — the entry an error belongs to.
std::string entryName(const std::string& file, const char* list, int index, const json& j) {
    std::string out = file + ": " + list + "[" + std::to_string(index) + "]";
    if (j.is_object() && j.contains("id") && j.at("id").is_string()) out += " '" + j.at("id").get<std::string>() + "'";
    return out + ": ";
}

SCClassDef::Grant grantFrom(const json& j, const AbilityBook& book, const std::string& at) {
    SCClassDef::Grant g;
    if (j.contains("abilities")) {
        if (!j.at("abilities").is_array()) throw Bad{at + "abilities: must be a list of ability ids"};
        int n = 0;
        for (const auto& a : j.at("abilities")) {
            const std::string where = at + "abilities[" + std::to_string(n++) + "]";
            if (!a.is_string()) throw Bad{where + ": must be an ability id"};
            if (!book.find(a.get<std::string>())) throw Bad{where + ": unknown ability '" + a.get<std::string>() + "'"};
            g.abilities.push_back(a.get<std::string>());
        }
    }
    if (j.contains("stats")) {
        const json& s = j.at("stats");
        if (!s.is_object()) throw Bad{at + "stats: must be an object"};
        for (const auto& [key, value] : s.items())
            if (key != "attack" && key != "defense" && key != "damage" && key != "hitPoints" && key != "speed")
                throw Bad{at + "stats." + key + ": unknown stat (attack, defense, damage, hitPoints, speed)"};
        g.attack    = intField(s, "attack", 0, at + "stats.");
        g.defense   = intField(s, "defense", 0, at + "stats.");
        g.damage    = intField(s, "damage", 0, at + "stats.");
        g.hitPoints = intField(s, "hitPoints", 0, at + "stats.");
        g.speed     = intField(s, "speed", 0, at + "stats.");
    }
    return g;
}

SCClassDef classFrom(const json& j, const AbilityBook& book) {
    static const char* kResourceKeys[] = {"Gold", "Wood", "Stone", "Obsidian", "Crystal"};
    SCClassDef c;
    c.id = textField(j, "id", "", true);
    c.faction = textField(j, "faction", "", true);
    c.style = textField(j, "style", "", true);
    if (!SCClassDef::knownStyle(c.style)) throw Bad{"style: must be defender, changer, booster or displacer"};
    c.name = textField(j, "name", "", true);
    c.description = textField(j, "description", "");
    if (c.faction.empty()) throw Bad{"faction: is empty"};

    UnitType& u = c.unit;
    u.id = c.id;
    u.name = c.name;
    u.description = c.description;
    u.title = textField(j, "title", "");
    u.faction = "companion";                 // fights as a companion: one figure, shielded, hunted
    u.abilities = {"companion"};
    if (!j.contains("stats") || !j.at("stats").is_object()) throw Bad{"stats: is missing"};
    const json& s = j.at("stats");
    for (const auto& [key, value] : s.items())
        if (key != "attack" && key != "defense" && key != "minDamage" && key != "maxDamage" && key != "hitPoints"
            && key != "speed" && key != "moveRange" && key != "shots" && key != "attackType")
            throw Bad{"stats." + key + ": unknown stat"};
    u.attack    = intField(s, "attack", 1, "stats.");
    u.defense   = intField(s, "defense", 1, "stats.");
    u.minDamage = intField(s, "minDamage", 1, "stats.");
    u.maxDamage = intField(s, "maxDamage", u.minDamage, "stats.");
    u.hitPoints = intField(s, "hitPoints", 0, "stats.");
    u.speed     = intField(s, "speed", 4, "stats.");
    u.moveRange = intField(s, "moveRange", 3, "stats.");
    u.shots     = intField(s, "shots", 0, "stats.");
    if (u.hitPoints < 1) throw Bad{"stats.hitPoints: must be 1 or more"};
    if (u.minDamage < 0 || u.maxDamage < u.minDamage) throw Bad{"stats.maxDamage: must not be below minDamage"};
    if (u.moveRange < 0 || u.shots < 0) throw Bad{"stats.moveRange: moveRange and shots must be 0 or more"};
    const std::string attackType = s.contains("attackType") ? textField(s, "attackType", "stats.") : "physical";
    if (attackType == "physical")      { u.attackType = AttackType::Physical; u.defBypassRatio = 0.0f; }
    else if (attackType == "piercing") { u.attackType = AttackType::Piercing; u.defBypassRatio = 0.5f; }
    else if (attackType == "magical")  { u.attackType = AttackType::Magical;  u.defBypassRatio = 1.0f; }
    else throw Bad{"stats.attackType: must be physical, piercing or magical"};
    if (j.contains("growth")) {
        const json& g = j.at("growth");
        if (!g.is_object()) throw Bad{"growth: must be an object"};
        u.levelGrowth = {intField(g, "hitPoints", 0, "growth."), intField(g, "attack", 0, "growth."),
                         intField(g, "defense", 0, "growth."), intField(g, "damage", 0, "growth.")};
    }
    if (j.contains("cost")) {
        const json& cost = j.at("cost");
        if (!cost.is_object()) throw Bad{"cost: must be an object of resource amounts"};
        for (const auto& [key, value] : cost.items()) {
            int slot = -1;
            for (int i = 0; i < RESOURCE_COUNT; ++i) if (key == kResourceKeys[i]) slot = i;
            if (slot < 0) throw Bad{"cost." + key + ": unknown resource"};
            if (!value.is_number_integer() || value.get<int>() < 0) throw Bad{"cost." + key + ": must be 0 or more"};
            u.cost[static_cast<Resource>(slot)] = value.get<int>();
        }
    }
    u.upkeep = intField(j, "upkeep", 100, "");
    if (u.upkeep < 0) throw Bad{"upkeep: must be 0 or more"};

    int highest = 1;
    if (j.contains("tree")) {
        if (!j.at("tree").is_array()) throw Bad{"tree: must be a list of level nodes"};
        int n = 0;
        for (const auto& nj : j.at("tree")) {
            const std::string at = "tree[" + std::to_string(n++) + "].";
            if (!nj.is_object()) throw Bad{at.substr(0, at.size() - 1) + ": must be an object"};
            SCClassDef::Node node;
            node.level = intField(nj, "level", 0, at);
            if (node.level < 1) throw Bad{at + "level: must be 1 or more"};
            node.needsBranch = textField(nj, "requires", at);
            node.grant = grantFrom(nj, book, at);
            if (nj.contains("choice")) {
                const json& options = nj.at("choice");
                if (!options.is_array() || options.size() != 2) throw Bad{at + "choice: needs exactly two options"};
                int k = 0;
                for (const auto& oj : options) {
                    const std::string oat = at + "choice[" + std::to_string(k++) + "].";
                    if (!oj.is_object()) throw Bad{oat.substr(0, oat.size() - 1) + ": must be an object"};
                    SCClassDef::Option option;
                    option.id = textField(oj, "id", oat, true);
                    option.name = textField(oj, "name", oat, true);
                    option.description = textField(oj, "description", oat);
                    option.grant = grantFrom(oj, book, oat);
                    node.choice.push_back(std::move(option));
                }
                if (node.choice[0].id == node.choice[1].id) throw Bad{at + "choice[1].id: both options have the same id"};
            }
            highest = std::max(highest, node.level);
            c.tree.push_back(std::move(node));
        }
    }
    // Branch ids are unique in a class; a level has one choice at most on any path;
    // "requires" names a branch of an earlier level.
    std::map<std::string, int> branchLevel;
    for (size_t i = 0; i < c.tree.size(); ++i)
        for (const auto& option : c.tree[i].choice)
            if (!branchLevel.emplace(option.id, c.tree[i].level).second)
                throw Bad{"tree[" + std::to_string(i) + "].choice: branch id '" + option.id + "' is used twice"};
    for (size_t i = 0; i < c.tree.size(); ++i) {
        const auto& node = c.tree[i];
        const std::string at = "tree[" + std::to_string(i) + "].";
        if (!node.needsBranch.empty()) {
            auto it = branchLevel.find(node.needsBranch);
            if (it == branchLevel.end()) throw Bad{at + "requires: unknown branch '" + node.needsBranch + "'"};
            if (it->second >= node.level) throw Bad{at + "requires: branch '" + node.needsBranch + "' is not chosen before this level"};
        }
        for (size_t k = 0; k < i; ++k)
            if (c.tree[k].level == node.level && c.tree[k].needsBranch == node.needsBranch)
                throw Bad{at + "level: level " + std::to_string(node.level) + " already has a node"
                          + (node.needsBranch.empty() ? "" : " for branch '" + node.needsBranch + "'")};
    }
    c.maxLevel = intField(j, "max_level", highest, "");
    if (c.maxLevel < highest) throw Bad{"max_level: is below the tree's highest level"};
    if (c.maxLevel > 30) throw Bad{"max_level: must be 30 or less"};
    return c;
}

} // namespace

std::optional<std::string> parseAbilities(const std::string& text, const std::string& file,
                                          const std::map<std::string, ObstacleKind>* kinds, AbilityBook& book) {
    json root;
    try { root = json::parse(text); }
    catch (const json::exception& e) { return file + ": not valid JSON: " + e.what(); }
    if (!root.is_object() || !root.contains("abilities") || !root.at("abilities").is_array())
        return file + ": abilities: must be a list";
    std::vector<std::string> seen;
    int index = 0;
    for (const auto& j : root.at("abilities")) {
        const std::string entry = entryName(file, "abilities", index++, j);
        if (!j.is_object()) return entry + "must be an object";
        try {
            AbilityDef def = abilityFrom(j, kinds);
            if (def.id.empty()) return entry + "id: is empty";
            if (std::find(seen.begin(), seen.end(), def.id) != seen.end()) return entry + "id: is defined twice";
            seen.push_back(def.id);
            book.add(std::move(def), true);
        } catch (const Bad& bad) { return entry + bad.what; }
    }
    return std::nullopt;
}

std::optional<std::string> parseScClasses(const std::string& text, const std::string& file,
                                          const AbilityBook& book, std::map<std::string, SCClassDef>& out) {
    json root;
    try { root = json::parse(text); }
    catch (const json::exception& e) { return file + ": not valid JSON: " + e.what(); }
    if (!root.is_object() || !root.contains("classes") || !root.at("classes").is_array())
        return file + ": classes: must be a list";
    int index = 0;
    for (const auto& j : root.at("classes")) {
        const std::string entry = entryName(file, "classes", index++, j);
        if (!j.is_object()) return entry + "must be an object";
        try {
            SCClassDef c = classFrom(j, book);
            if (c.id.empty()) return entry + "id: is empty";
            if (out.count(c.id)) return entry + "id: is defined twice";
            const std::string id = c.id;
            out.emplace(id, std::move(c));
        } catch (const Bad& bad) { return entry + bad.what; }
    }
    return std::nullopt;
}

// ── A class character in battle ───────────────────────────────────────────────

AuraSummary auraSummary(const AbilityDef& def, int level) {
    AuraSummary out;
    StatPool pool;
    for (const AbilityEffect& e : def.effects) {
        if (e.type != AbilityEffect::Type::Aura || level < e.minLevel) continue;
        pool.add(e.mods);
        out.radius = std::max(out.radius, e.radius);
        (e.foes ? out.foes : out.friends) = true;
    }
    out.mods = pool.total();
    return out;
}

std::optional<std::string> buildScUnit(const SCClassDef& cls, int level, const std::vector<std::string>& branches,
                                       bool player, const AbilityBook& book, CombatUnit& out, std::string* detail) {
    const std::string who = "class '" + cls.id + "': ";
    const std::string name = cls.name.empty() ? cls.id : cls.name;
    // The player's sentence, and the same in ids.
    auto problem = [&](const std::string& shown, const std::string& ids) {
        if (detail) *detail = who + ids;
        return shown;
    };
    auto optionName = [](const SCClassDef::Option& o) { return o.name.empty() ? o.id : o.name; };
    if (level < 1 || level > cls.maxLevel)
        return problem(name + " has levels 1 to " + std::to_string(cls.maxLevel) + ", not " + std::to_string(level) + ".",
                       "level must be between 1 and " + std::to_string(cls.maxLevel));
    CombatUnit u = CombatUnit::companion(&cls.unit, level, player);
    u.scClass = cls.id;
    std::vector<std::string> used;
    auto chosen = [&](const std::string& id) { return std::find(branches.begin(), branches.end(), id) != branches.end(); };
    auto apply = [&](const SCClassDef::Grant& g) -> std::optional<std::string> {
        u.attackBonus  += g.attack;
        u.defenseBonus += g.defense;
        u.damageBonus  += g.damage;
        u.hpBonus      += g.hitPoints;
        u.speedBonus   += g.speed;
        for (const auto& id : g.abilities) {
            const AbilityDef* def = book.find(id);
            if (!def) return problem(who + "unknown ability '" + id + "'", "unknown ability '" + id + "'");
            u.grant(def);
        }
        return std::nullopt;
    };
    // Levels in order, so a node's "requires" sees the choices made below it.
    std::vector<const SCClassDef::Node*> nodes;
    for (const auto& node : cls.tree) if (node.level <= level) nodes.push_back(&node);
    std::stable_sort(nodes.begin(), nodes.end(), [](const auto* a, const auto* b) { return a->level < b->level; });
    for (const auto* node : nodes) {
        if (!node->needsBranch.empty() && std::find(used.begin(), used.end(), node->needsBranch) == used.end()) continue;
        if (auto e = apply(node->grant)) return e;
        if (node->choice.empty()) continue;
        const bool first = chosen(node->choice[0].id), second = chosen(node->choice[1].id);
        if (first == second)
            return problem(name + " at level " + std::to_string(node->level) + (first ? " takes one path, not both: " : " needs a path: ")
                               + optionName(node->choice[0]) + " or " + optionName(node->choice[1]) + ".",
                           "level " + std::to_string(node->level) + (first ? " takes one branch, not both: " : " needs a branch: ")
                               + node->choice[0].id + " or " + node->choice[1].id);
        const auto& option = node->choice[first ? 0 : 1];
        used.push_back(option.id);
        u.scChosenBranches[node->level] = option.id;
        if (auto e = apply(option.grant)) return e;
    }
    for (const auto& id : branches)
        if (std::find(used.begin(), used.end(), id) == used.end()) {
            std::string path = "'" + id + "'";   // its name, if the class has such a path at all
            for (const auto& node : cls.tree)
                for (const auto& option : node.choice) if (option.id == id) path = optionName(option);
            return problem(name + " at level " + std::to_string(level) + " cannot take the path " + path + ".",
                           "branch '" + id + "' is not open at level " + std::to_string(level));
        }
    u.hpLeft = u.maxHp();
    out = std::move(u);
    return std::nullopt;
}
