#pragma once
#include "CombatUnit.h"
#include "world/SpellDef.h"
#include <vector>
#include <string>

/*
 * CombatArmy — a named collection of creature stacks entering a battle.
 *
 * Pure data.  CombatEngine owns two of these and never exposes mutable
 * references outside itself.
 */
struct CombatArmy {
    std::string             ownerName;
    std::vector<CombatUnit> stacks;
    bool                    isPlayer = false;
    // The commander's battle spells (items that grant them): CombatEngine::castSpell.
    // `def` must outlive the battle; usesLeft counts down from its usesPerBattle
    // (-1 = no limit); readyRound is the first round it may be cast (its cooldown).
    struct Spell { const SpellDef* def = nullptr; int usesLeft = 0; int readyRound = 1; };
    std::vector<Spell>      spells;
    // False (nothing changes) for a spell a battle cannot cast, or one already there.
    bool addSpell(const SpellDef* def) {
        if (!def || !def->battleCast()) return false;
        for (const auto& s : spells) if (s.def->id == def->id) return false;
        spells.push_back({def, def->usesPerBattle > 0 ? def->usesPerBattle : -1, 1});
        return true;
    }

    bool allDead() const {
        for (const auto& s : stacks)
            if (!s.isDead()) return false;
        return true;
    }
};
