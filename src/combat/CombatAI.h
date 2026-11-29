#pragma once
#include "hex/HexCoord.h"
#include <optional>
#include <string>
#include <vector>

class CombatEngine;

/*
 * CombatAI — scored-heuristic driver for any combat stack.
 *
 * Works for enemy turns, friendly auto-battle (TAB / Godot "Auto-battle") and
 * headless auto-resolve (AdventureSession::autoBattle, battle_sim, demo_bot).
 * Depends only on CombatEngine's public interface — no SDL, no GL.
 *
 * Rules (HoMM3): a melee stack may walk and strike in one turn; shooters with
 * ammo shoot or move.  Every candidate ends the turn:
 *
 *   Attack  — one candidate per (standing hex, target): shoot from here,
 *             strike from here, or walk to any legal hex next to the target
 *             and strike.  value = threat removed from the target (its
 *             damage-per-turn × fraction of its HP destroyed, expected value
 *             of the real damage formula, exact pinning for that hex) + bonus
 *             for wiping the stack − threat lost to retaliation, plus the
 *             prospects of the hex we end on minus our exposure there.
 *   Move    — walk without striking: best (discounted) attack set up for next
 *             turn — flanking hexes score higher, targets already claimed by
 *             allies are devalued (spreading), crowded hexes cost a little —
 *             minus exposure.
 *   Defend  — hold position (defence bonus lowers exposure); never preferred
 *             over an available strike.
 *
 * Exposure = expected strikes from melee foes that act before our next turn
 * and can reach the hex (move + attack), net of our retaliation.  Its weight
 * fades out by round 4 (and is off when only the other side has shooters), so
 * the weaker side may hold for a round or two but never stalls a battle.
 *
 * Companions (single figures with an aura) are valued kCompanionValue× their
 * damage: the AI hunts the other side's and shields its own.  Shots are
 * valued through line of sight (a blocked shot does half damage).  Every walk
 * is charged for the reaction shots it would draw (CombatEngine::reactionsTo).
 *
 * Breaking through: a stack that cannot reach any enemy at all, because
 * obstacles wall it in (or wall the enemy in), attacks the first obstacle on
 * the cheapest way to the nearest enemy (each obstacle costs the turns needed
 * to break it), walking up to it first, instead of idling (breachTarget).
 *
 * Reckless (a unit with the "reckless" ability, UnitType::isReckless): no
 * scoring. It strikes the nearest enemy it can reach this turn; otherwise it
 * follows the cheapest way to the nearest enemy (the same costs as breaking
 * through), hacking at the first obstacle on it when that is the cheaper way,
 * else walking as far along it as it can. CombatSession plays such a stack's
 * turns itself even in the player's army: the player cannot hold it back.
 *
 * The commander's spells (CombatEngine::castSpell: free, a set number per
 * battle and/or a cooldown in rounds) are cast on the side's first turn that
 * allows it, and again on the first turn after each cooldown, before the stack
 * acts; never on a mad or a reckless stack's turn.
 *
 * Abilities (data: Ability.h) are scored by what their effects do, never by
 * which ability or class they belong to, in the same currency as attacks
 * (threat = damage per turn):
 *   status          threat changed over its turns (a point of attack ~5% damage,
 *                   of defence ~3%), times the chance of the roll; not on a stack
 *                   that already carries it. Weaken the strongest threat in
 *                   range, bless the most dangerous friend.
 *   push / pull     on an enemy: frees one of our shooters or characters from an
 *                   enemy next to it, drags an enemy shooter into our reach, or
 *                   carries a melee stack out of reach of everything it could
 *                   strike; the reverse counts against. On a friend: takes a
 *                   shooter or character away from the enemy next to it, or
 *                   brings a melee stack within a walk of an enemy; the reverse
 *                   counts against.
 *   place_obstacle  worth it where it shuts an enemy melee stack out of reaching
 *                   our shooters and characters this turn (only for the side that
 *                   shoots more: a wall buys time), and where an opaque one leaves
 *                   an enemy shooter nobody to shoot at; less what it costs: our
 *                   own melee shut out, our shooters' lines blocked.
 *   clear_obstacle  the same the other way round: our melee let through, our
 *                   shooters' lines opened, less what it opens for the enemy. A
 *                   stack walled off from every enemy removes the obstacle in
 *                   its way instead of hacking at it.
 *   aura            no action: every hex the carrier may end on is worth what
 *                   the aura would give the friends (or cost the foes) around it.
 * An ability is a candidate only when its value is above zero, so having one
 * is never worse than not having it. One that does not end the turn is used
 * first (once), then the turn is chosen as usual.
 *
 * Randomness: the best action is picked by a softmax over candidates within a
 * few percent of the top score, using engine.aiRng() — deterministic for a
 * given CombatEngine::setSeed(), different between battles otherwise.
 */
class CombatAI {
public:
    // Compute and execute the best single action for the current actor.
    // Caller is responsible for ensuring it is not the human player's turn
    // (or that auto-battle mode is active). A mad stack (rabies) is always
    // played here, whichever side it is on: CombatEngine::doMadTurn.
    static void takeTurn(CombatEngine& engine);

    // One scored option, exposed for tests and debugging.
    struct Candidate {
        enum class Kind { Attack, Move, Defend, Ability };
        Kind     kind   = Kind::Defend;
        int      target = -1;   // enemy stack index (Attack)
        HexCoord hex;           // destination (Move), standing hex (Attack), target hex (Ability)
        double   score  = 0.0;
        std::string ability;    // ability id (Ability)
        bool     free   = false; // Ability that does not end the turn: its score is its own worth only
    };

    // All candidates for the current actor with their scores (unsorted).
    static std::vector<Candidate> scoreActions(const CombatEngine& engine);

    // The candidate takeTurn() would choose (uses and advances engine.aiRng()).
    static Candidate chooseAction(CombatEngine& engine);

    // The obstacle the active stack should break, or nullopt while some enemy
    // can be attacked or walked to around the obstacles (stacks are ignored:
    // they move). See "Breaking through" above.
    static std::optional<HexCoord> breachTarget(const CombatEngine& engine);
};
