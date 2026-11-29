#include "Skirmish.h"
#include "core/ResourceManager.h"
#include <algorithm>
#include <cctype>
#include <cmath>
#include <map>
#include <random>

int Skirmish::stackCost(const UnitType& unit, int count) {
    return unit.cost[Resource::Gold] * std::max(0, count);
}

int Skirmish::characterCost(const SCClassDef& cls, int level) {
    return static_cast<int>(std::lround(cls.unit.cost[Resource::Gold] * (1.0 + kLevelPremium * (std::max(1, level) - 1))));
}

int Skirmish::pieceCost(const ArmyPiece& piece, const ResourceManager& resources) {
    switch (piece.kind) {
    case ArmyPiece::Kind::Stack:
        if (const UnitType* unit = resources.unit(piece.id)) return stackCost(*unit, piece.count);
        return 0;
    case ArmyPiece::Kind::ClassCharacter:
        if (const SCClassDef* cls = resources.scClass(piece.id)) return characterCost(*cls, piece.level);
        return 0;
    case ArmyPiece::Kind::Companion: return 0;
    }
    return 0;
}

int Skirmish::armyCost(const ArmySpec& army, const ResourceManager& resources) {
    int total = 0;
    for (const auto& piece : army.pieces) total += pieceCost(piece, resources);
    return total;
}

Skirmish::Check Skirmish::check(const ArmySpec& army, const ResourceManager& resources, int budget) {
    Check out;
    out.cost = armyCost(army, resources);
    out.left = budget - out.cost;
    for (const auto& piece : army.pieces)
        if (piece.kind == ArmyPiece::Kind::Companion) {
            const UnitType* unit = resources.unit(piece.id);
            out.error = (unit ? unit->name : piece.id) + " is not for hire in a skirmish.";
            out.detail = "companion '" + piece.id + "' is not for hire in a skirmish";
            return out;
        }
    CombatArmy built;
    if (auto error = buildArmy(army, resources, true, built, &out.detail)) { out.error = *error; return out; }
    if (out.cost > budget) {
        out.error = "The army costs " + std::to_string(out.cost) + " gold: " + std::to_string(out.cost - budget)
                    + " more than the " + std::to_string(budget) + " there is.";
        out.detail = out.error;
        return out;
    }
    out.ok = true;
    return out;
}

Skirmish::Suggestion Skirmish::suggest(const ResourceManager& resources, const std::string& faction, int budget, uint32_t seed) {
    Suggestion out;
    std::mt19937 rng(seed);
    auto below = [&](int n) { return static_cast<int>(rng() % static_cast<uint32_t>(std::max(1, n))); };
    auto shuffle = [&](auto& list) {   // by hand: std::shuffle differs between standard libraries
        for (int i = static_cast<int>(list.size()) - 1; i > 0; --i) std::swap(list[i], list[below(i + 1)]);
    };
    auto fail = [&](const std::string& why) {
        out.army = {};
        out.check = {};
        out.check.left = budget;
        out.check.error = out.check.detail = why;
        return out;
    };
    std::vector<const UnitType*> troops;   // by tier, then name
    if (playableFaction(faction))
        for (const UnitType* unit : resources.unitsByTier())
            if (unit->faction == faction && unit->cost[Resource::Gold] > 0) troops.push_back(unit);
    const std::string* called = resources.factionName(faction);
    if (troops.empty()) return fail("There are no troops to hire for '" + (called ? *called : faction) + "'.");

    // 1. Characters.
    std::vector<const SCClassDef*> classes;
    for (const auto& [id, cls] : resources.scClasses())
        if (cls.faction == faction) classes.push_back(&cls);
    shuffle(classes);
    std::vector<ArmyPiece> characters;
    int left = budget;
    for (const SCClassDef* cls : classes) {
        if (static_cast<int>(characters.size()) >= ArmyRule::MAX_SPECIALS) break;
        const int price = characterCost(*cls, 1);
        if (budget - (left - price) > budget * kSuggestCharacterShare) continue;
        characters.push_back(ArmyPiece::character(cls->id, 1));
        left -= price;
    }

    // 2. Troops: which kinds, one of each, then the gold by weight.
    std::vector<const UnitType*> kinds = troops;
    shuffle(kinds);
    const int room = ArmyRule::stackRoom(static_cast<int>(characters.size()));
    const int most = std::min({room, 5, static_cast<int>(kinds.size())});
    kinds.resize(static_cast<size_t>(std::min(most, 3) + below(most - std::min(most, 3) + 1)));
    auto price = [](const UnitType* unit) { return unit->cost[Resource::Gold]; };
    auto oneOfEach = [&] { int sum = 0; for (const UnitType* unit : kinds) sum += price(unit); return sum; };
    while (!kinds.empty() && oneOfEach() > left)
        kinds.erase(std::max_element(kinds.begin(), kinds.end(), [&](const UnitType* a, const UnitType* b) { return price(a) < price(b); }));
    if (kinds.empty()) {
        // Not even one troop beside the characters: without them, then.
        if (!characters.empty()) {
            for (const UnitType* unit : troops)
                if (price(unit) <= budget) { kinds.push_back(unit); break; }
            characters.clear();
            left = budget;
        }
        if (kinds.empty()) return fail(std::to_string(budget) + " gold buys no troops of '" + (called ? *called : faction) + "'.");
    }
    std::sort(kinds.begin(), kinds.end(), [&](const UnitType* a, const UnitType* b) {
        return std::find(troops.begin(), troops.end(), a) < std::find(troops.begin(), troops.end(), b);
    });
    std::vector<int> counts(kinds.size(), 1), weights(kinds.size());
    left -= oneOfEach();
    int weightSum = 0;
    for (int& w : weights) { w = 1 + below(3); weightSum += w; }
    const int pool = left;
    for (size_t i = 0; i < kinds.size(); ++i) {
        const int more = static_cast<int>(static_cast<long long>(pool) * weights[i] / weightSum / price(kinds[i]));
        counts[i] += more;
        left -= more * price(kinds[i]);
    }
    // 3. Change, dearest first.
    std::vector<size_t> dearest(kinds.size());
    for (size_t i = 0; i < dearest.size(); ++i) dearest[i] = i;
    std::stable_sort(dearest.begin(), dearest.end(), [&](size_t a, size_t b) { return price(kinds[a]) > price(kinds[b]); });
    for (size_t i : dearest) {
        const int more = left / price(kinds[i]);
        counts[i] += more;
        left -= more * price(kinds[i]);
    }
    for (size_t i = 0; i < kinds.size(); ++i) out.army.pieces.push_back(ArmyPiece::stack(kinds[i]->id, counts[i]));
    for (auto& piece : characters) out.army.pieces.push_back(std::move(piece));
    out.check = check(out.army, resources, budget);
    return out;
}

nlohmann::json Skirmish::auraJson(const AbilityDef& def, int level) {
    const AuraSummary aura = auraSummary(def, level);
    return {{"attack", aura.mods.attack}, {"defense", aura.mods.defense}, {"speed", aura.mods.speed},
            {"damage_pct", aura.mods.damagePct}, {"radius", aura.radius}, {"affects", aura.affects()}};
}

nlohmann::json Skirmish::catalog(const ResourceManager& resources) {
    using Json = nlohmann::json;
    auto abilities = [&](const std::vector<std::string>& ids, int level) {
        Json out = Json::array();
        for (const auto& id : ids) {
            const AbilityDef* def = resources.abilities().find(id);
            out.push_back({{"id", id}, {"name", def ? def->name : id}, {"description", def ? def->description : std::string{}},
                           {"kind", def ? AbilityDef::kindName(def->kind) : ""}});
            if (def && def->kind == AbilityDef::Kind::Aura) out.back()["aura"] = auraJson(*def, level);
        }
        return out;
    };
    auto grant = [&](const SCClassDef::Grant& g, int level) {
        return std::pair<Json, Json>{abilities(g.abilities, level),
                                     Json{{"attack", g.attack}, {"defense", g.defense}, {"damage", g.damage},
                                          {"hitPoints", g.hitPoints}, {"speed", g.speed}}};
    };
    std::map<std::string, Json> factions;
    for (const UnitType* unit : resources.unitsByTier()) {
        if (!playableFaction(unit->faction)) continue;
        Json& faction = factions[unit->faction];
        if (faction.is_null()) {
            std::string name = unit->faction;
            name[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(name[0])));
            if (const std::string* called = resources.factionName(unit->faction)) name = *called;
            faction = {{"id", unit->faction}, {"name", name}, {"units", Json::array()}, {"classes", Json::array()}};
        }
        faction["units"].push_back({{"id", unit->id}, {"name", unit->name}, {"tier", unit->tier},
            {"cost_gold", stackCost(*unit, 1)}, {"hitPoints", unit->hitPoints}, {"attack", unit->attack},
            {"defense", unit->defense}, {"minDamage", unit->minDamage}, {"maxDamage", unit->maxDamage},
            {"speed", unit->speed}, {"moveRange", unit->moveRange}, {"shots", unit->shots},
            {"abilities", unit->abilities}, {"description", unit->description}});
    }
    for (const auto& [id, cls] : resources.scClasses()) {
        auto found = factions.find(cls.faction);
        if (found == factions.end()) continue;   // a class of a faction with no troops is not offered
        Json costs = Json::array();
        for (int level = 1; level <= cls.maxLevel; ++level) costs.push_back(characterCost(cls, level));
        Json tree = Json::array();
        for (const auto& node : cls.tree) {
            auto [given, stats] = grant(node.grant, node.level);
            Json choice = Json::array();
            for (const auto& option : node.choice) {
                auto [optionGiven, optionStats] = grant(option.grant, node.level);
                choice.push_back({{"id", option.id}, {"name", option.name}, {"description", option.description},
                                  {"abilities", optionGiven}, {"stats", optionStats}});
            }
            tree.push_back({{"level", node.level}, {"requires", node.needsBranch}, {"abilities", given}, {"stats", stats},
                            {"choice", choice}});
        }
        const UnitType& u = cls.unit;
        found->second["classes"].push_back({{"id", cls.id}, {"name", cls.name}, {"title", u.title}, {"style", cls.style},
            {"description", cls.description}, {"max_level", cls.maxLevel}, {"cost_gold_by_level", costs},
            {"stats", {{"hitPoints", u.hitPoints}, {"attack", u.attack}, {"defense", u.defense}, {"minDamage", u.minDamage},
                       {"maxDamage", u.maxDamage}, {"speed", u.speed}, {"moveRange", u.moveRange}, {"shots", u.shots}}},
            {"growth", {{"hitPoints", u.levelGrowth.hitPoints}, {"attack", u.levelGrowth.attack},
                        {"defense", u.levelGrowth.defense}, {"damage", u.levelGrowth.damage}}},
            {"tree", tree}});
    }
    Json out = {{"rule", {{"slots", ArmyRule::SLOTS}, {"max_specials", ArmyRule::MAX_SPECIALS},
                          {"min_stacks", ArmyRule::MIN_STACKS}, {"level_premium", kLevelPremium}}},
                {"factions", Json::array()}, {"layouts", Json::array()}, {"budgets", Json::array()}};
    for (auto& [id, faction] : factions) out["factions"].push_back(std::move(faction));
    auto layout = [&](const CombatLayout& l) {
        out["layouts"].push_back({{"id", l.id}, {"name", l.name.empty() ? l.id : l.name}, {"width", l.width},
                                  {"height", l.height}, {"symmetric", !symmetryProblem(l)}});   // what it is, not what it claims
    };
    bool hasField = false;
    for (const auto& l : resources.combatLayouts().layouts) { layout(l); hasField = hasField || l.id == "field"; }
    if (!hasField) layout(CombatLayout::field());   // the built-in open field, when the data does not define it
    for (int gold : kBudgets) out["budgets"].push_back(gold);
    return out;
}
