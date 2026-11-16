#pragma once
#include <string>

/*
 * ArmyRule — how big an army is, in one place.
 *
 * An army has seven slots: five hold a troop stack only, and two are
 * flexible: each holds either a special character or one more troop stack.
 * So 5 stacks + 2 characters, 6 + 1 and 7 + 0 are all legal; never more than
 * two characters, never more than seven pieces, and never an army without a
 * troop stack. Every place that limits a battle army reads this (CombatSession
 * and ArmySpec, AdventureSession::autoBattle and battleCompanions, battle_sim,
 * the deployment zones of a CombatLayout).
 *
 * The hero's own storage on the adventure map (Hero::ARMY_SLOTS) is still five
 * stacks; only battles know the flexible slots so far.
 */
struct ArmyRule {
    static constexpr int SLOTS        = 7;   // pieces one side brings to a battle
    static constexpr int MAX_SPECIALS = 2;   // the flexible slots
    static constexpr int MIN_STACKS   = 1;

    // Troop stacks an army with `specials` characters may field.
    static constexpr int stackRoom(int specials) { return SLOTS - specials; }

    static constexpr bool legal(int stacks, int specials) {
        return specials >= 0 && specials <= MAX_SPECIALS && stacks >= MIN_STACKS && stacks + specials <= SLOTS;
    }

    // What is wrong with an army of that shape ("" = legal).
    static std::string problem(int stacks, int specials) {
        if (stacks < MIN_STACKS) return "An army needs at least one troop stack.";
        if (specials > MAX_SPECIALS)
            return "An army has at most " + std::to_string(MAX_SPECIALS) + " special characters.";
        if (stacks + specials > SLOTS)
            return "An army has " + std::to_string(SLOTS) + " slots: at most " + std::to_string(stackRoom(specials))
                   + " troop stacks beside " + std::to_string(specials) + " special character" + (specials == 1 ? "" : "s") + ".";
        return {};
    }
};
