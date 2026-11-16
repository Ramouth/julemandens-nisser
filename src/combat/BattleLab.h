#pragma once
#include "combat/ArmySpec.h"
#include "combat/CombatLayout.h"
#include <cstdint>
#include <map>
#include <optional>
#include <string>

class ResourceManager;

/*
 * BattleLab — the balance bench: whole battles played by CombatAI on both
 * sides, seeded, many times. No window, no JSON; battle_sim is its command line.
 *
 * Where a side starts gives nothing on a layout that is its own image
 * (FieldSymmetry; initiative ties go by a seeded coin, the enemy side deploys
 * as the player side's image): a mirror match there measures 50% within noise
 * (battle_sim's mirror mode, and a test). On an authored, uneven layout it
 * still matters, so a fair comparison plays every matchup from both sides:
 * playBothSides() reports each half and the two together.
 *
 * worth() prices a special character in gold: with base army A and character
 * C, it looks for the gold G of extra troops (A's own stacks, grown in
 * proportion to their value) such that A + C against A + G wins half the
 * time, both sides swapped. It is a measurement with noise: see the spread
 * battle_sim prints.
 *
 * Game i of a run uses seed + i (initiative, damage and AI dice), so the same
 * call gives the same numbers.
 */
struct MatchTally {
    int  runs = 0;
    int  wins = 0;         // army A won
    int  losses = 0;
    int  unfinished = 0;   // still fighting at the turn cap: counted as half a win each
    long rounds = 0;       // summed over the games
    int  specialFell = 0;  // games in which a special character of army A fell
    double winRate() const { return runs ? (wins + 0.5 * unfinished) / runs : 0.0; }
    double avgRounds() const { return runs ? double(rounds) / runs : 0.0; }
};

struct SideSwap {
    MatchTally asPlayer;   // A deployed in the player zone and B in the enemy zone
    MatchTally asEnemy;    // the other way round; still counted from A's side
    // A's win rate over both halves.
    double combined() const { return (asPlayer.winRate() + asEnemy.winRate()) / 2; }
    // How often the player-zone side won, whoever it was (0.5 = the sides are even).
    double playerSideRate() const { return (asPlayer.winRate() + (1.0 - asEnemy.winRate())) / 2; }
};

struct WorthResult {
    int      gold = 0;         // extra troops, in gold, that match the character
    double   winRate = 0;      // the character's side at that gold (near 0.5 when found)
    bool     bounded = true;   // false = even the largest army tried did not match it (gold is a floor)
    int      battles = 0;      // battles played to find it
    ArmySpec opponent;         // the base army grown by `gold`
};

// How CombatAI used one active ability over a run of battles: what battle_sim's
// `abilities` mode prints. Every turn of a living carrier counts once, under the
// first of these that holds: the ability was used; it was on cooldown; the
// carrier was engaged (an `unengaged` ability); it had no legal target; no use
// of it was worth anything to the scorer; or another action scored higher.
struct AbilityUse {
    int uses[2] = {0, 0};      // [0] by the player-zone army, [1] by the enemy-zone army
    int battles[2] = {0, 0};   // battles in which that side used it at least once
    int turns = 0;             // turns of its carriers, both sides
    int onCooldown = 0, engaged = 0, noTarget = 0, worthless = 0, outscored = 0;
    int total() const { return uses[0] + uses[1]; }
};
struct AbilityTally {
    int battles = 0;
    std::map<std::string, AbilityUse> byId;   // every active ability either army carries
};

namespace BattleLab {
// One battle, A on the player side: true = A won, false = B won, nullopt = turn cap.
// `rounds` (if given) receives the round it ended in; `playerLostSpecial` and
// `enemyLostSpecial` whether a special character of that side fell.
std::optional<bool> playOne(const ResourceManager& resources, const CombatArmy& a, const CombatArmy& b,
                            const CombatLayout& layout, uint32_t seed, int* rounds = nullptr,
                            bool* playerLostSpecial = nullptr, bool* enemyLostSpecial = nullptr);

// `runs` battles with A on the player side. An army that cannot be built is
// reported through `error` (and nothing is played).
MatchTally playMatch(const ResourceManager& resources, const ArmySpec& a, const ArmySpec& b,
                     const CombatLayout& layout, int runs, uint32_t seed, std::string* error = nullptr);

// `runs` battles each way.
SideSwap playBothSides(const ResourceManager& resources, const ArmySpec& a, const ArmySpec& b,
                       const CombatLayout& layout, int runs, uint32_t seed, std::string* error = nullptr);

// `runs` battles with A on the player side, counting what the AI did with every
// active ability in either army. The battles are playMatch's (same seeds, same play).
AbilityTally abilityUse(const ResourceManager& resources, const ArmySpec& a, const ArmySpec& b,
                        const CombatLayout& layout, int runs, uint32_t seed, std::string* error = nullptr);

// `base` with `gold` more of its own troops: each stack grown in proportion to
// its value, the change spent on whatever troop it still buys. `spent` (if
// given) = what the added troops cost: at most `gold`, short of it by less than
// the cheapest troop.
ArmySpec withExtraGold(const ResourceManager& resources, const ArmySpec& base, int gold, int* spent = nullptr);

// See above. `runs` battles each way per step of the search.
WorthResult worth(const ResourceManager& resources, const ArmySpec& base, const ArmyPiece& character,
                  const CombatLayout& layout, int runs, uint32_t seed, std::string* error = nullptr);
}
