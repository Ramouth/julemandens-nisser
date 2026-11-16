#pragma once
#include "combat/ArmySpec.h"
#include <nlohmann/json.hpp>
#include <cstdint>
#include <string>
#include <vector>

class ResourceManager;
struct SCClassDef;
struct UnitType;

/*
 * Skirmish — one even battle bought with gold: each side gets the same
 * budget, fills up to ArmyRule::SLOTS slots (at most ArmyRule::MAX_SPECIALS
 * class characters) and fights once, against the AI or hotseat.
 *
 * The price rule lives here and nowhere else (ArmySpec::gold reads it too):
 *   a troop stack        count x the unit's gold cost. The other resources a
 *                        unit costs on the adventure map (wood, stone, ...) are
 *                        ignored: a skirmish has only gold.
 *   a class character    its class's gold cost x (1 + kLevelPremium x (level - 1)):
 *                        every level above the first adds half the hire price.
 *   a named companion    not for sale (campaign characters): check() refuses it.
 *
 * catalog() is everything a setup screen shows, check() everything it may
 * ask about an army, suggest() the army the computer brings: the screen
 * computes no rule itself.
 */
namespace Skirmish {

// Each level above the first costs this share of the class's hire price.
constexpr double kLevelPremium = 0.5;
// Budgets the setup screen offers (gold per side).
constexpr int kBudgets[] = {2000, 3500, 5000, 8000};
// Rosters with these unit factions are not offered ("" = neutral).
inline bool playableFaction(const std::string& faction) {
    return !faction.empty() && faction != "companion" && faction != "neutral";
}

int stackCost(const UnitType& unit, int count);
int characterCost(const SCClassDef& cls, int level);
// One piece's price (0 for a piece that has none: an unknown id, a named companion).
int pieceCost(const ArmyPiece& piece, const ResourceManager& resources);
int armyCost(const ArmySpec& army, const ResourceManager& resources);

// ok: the army may be fielded for `budget` (a legal shape by ArmyRule, every
// piece known, buildable and for sale, and cost <= budget). cost is what could
// be priced even when not ok; left = budget - cost (negative = over budget).
struct Check {
    bool        ok = false;
    int         cost = 0;
    int         left = 0;
    std::string error;    // for the player: names, not ids ("Tarian at level 2 needs a path: ...")
    std::string detail;   // the same in ids, for logs and tests ("class 'cruth_defender': level 2 needs a branch: ...")
};
Check check(const ArmySpec& army, const ResourceManager& resources, int budget);

// A ready-made army of `faction` for `budget`: what the computer fields, and a
// start for a player who does not want to build one. The whole rule:
//   1. Characters. The faction's classes in a seeded order; each one that keeps
//      the characters' cost within kSuggestCharacterShare of the budget is hired
//      at level 1, up to ArmyRule::MAX_SPECIALS.
//   2. Troops. Three to five of the faction's units (seeded: how many, and
//      which), never more than ArmyRule leaves room for; a kind is dropped
//      (dearest first) while one of each does not fit. Each kind gets a seeded
//      weight of 1 to 3, and the gold left is spent on them in that proportion.
//   3. Change. What is still left buys more of the chosen troops, dearest
//      first: less than the cheapest chosen troop's price stays unspent.
// Stacks come first (by tier, then name), then the characters. The same call
// gives the same army; another seed, another one. check.ok is false (the error
// says why) when the faction has no troops or the budget buys none of them.
constexpr double kSuggestCharacterShare = 0.4;
struct Suggestion {
    ArmySpec army;
    Check    check;   // of `army` against the budget
};
Suggestion suggest(const ResourceManager& resources, const std::string& faction, int budget, uint32_t seed);

// What an aura ability gives a carrier of `level`, as the catalogue and the
// battle snapshot show it: {attack, defense, speed, damage_pct, radius,
// affects: "friends" | "foes" | "both"} (AuraSummary).
nlohmann::json auraJson(const AbilityDef& def, int level);

// {rule: {slots, max_specials, min_stacks, level_premium},
//  factions: [{id, name, units: [{id, name, tier, cost_gold, hitPoints, attack, defense, minDamage,
//                                 maxDamage, speed, moveRange, shots, abilities: [tag], description}],
//              classes: [{id, name, title, style, description, max_level, cost_gold_by_level: [level 1, 2, ...],
//                         stats: {hitPoints, attack, defense, minDamage, maxDamage, speed, moveRange, shots},
//                         growth: {hitPoints, attack, defense, damage}   (per level above 1),
//                         tree: [{level, requires ("" = always),
//                                 abilities: [{id, name, description, kind, aura (kind aura only: auraJson at the node's level)}],
//                                 stats: {attack, defense, damage, hitPoints, speed},
//                                 choice: [] or two of {id, name, description, abilities, stats}}]}]}],
//  layouts: [{id, name, width, height, symmetric}],
//  budgets: [gold, ...]}
// A faction's name is the data's (units.json "factions": [{"id", "name"}]), else its id
// capitalised; a layout's is its "name" in combat_layouts.json, else its id.
// A layout's "symmetric" is measured (symmetryProblem), whether or not the file claims it.
// Factions: those with at least one unit of a playableFaction, in id order;
// units by tier, then name; a faction's classes by id.
nlohmann::json catalog(const ResourceManager& resources);

}
