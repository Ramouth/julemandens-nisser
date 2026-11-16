#pragma once
#include "combat/CombatLayout.h"
#include "world/Resources.h"
#include "world/UnitType.h"
#include <map>
#include <optional>
#include <string>
#include <vector>

/*
 * Abilities and special-character classes — data, not code.
 *
 * Two optional files, loaded by ResourceManager (a missing file is not an
 * error: the built-in legacy abilities below still work). Every load error
 * names the file, the entry and the field, e.g.
 *   data/abilities.json: abilities[2] 'shove': effects[0].distance: must be 1 or more
 *
 * ── data/abilities.json ─────────────────────────────────────────────────────
 * { "abilities": [ {
 *     "id": "shove",                 required, unique (an id also listed in a
 *                                    unit's units.json "abilities" gives that unit the ability)
 *     "name": "Shove",               required
 *     "description": "...",
 *     "kind": "active",              active | passive | aura
 *     "targeting": "enemy",          active only: enemy | friend | empty_hex | obstacle | self | none
 *     "range": 3,                    hexes from the caster to the target (0 = any distance)
 *     "cooldown": 2,                 own turns it sits out after a use (0 = usable every turn)
 *     "unengaged": false,            true = not while a living enemy stands next to the caster
 *     "ends_turn": true,             false = the unit may still act this turn (once per turn at most)
 *     "roll": {"die": 6, "success": 3},   optional: fails (turn and cooldown still spent) below `success`
 *     "effects": [ ... ]             required, at least one
 * } ] }
 *
 * Effect primitives ("type"); every effect takes "min_level" (default 1: the
 * caster's level it needs, so one ability can grow with its character):
 *   aura            kind aura. "radius" (1+), "affects": friends | foes, and any of
 *                   "attack", "defense", "speed", "damage_pct" (dealt damage, +25 = +25%).
 *                   Applies to living stacks of that side within the radius, never to
 *                   its source. Auras do not stack: per stat the strongest bonus and the
 *                   strongest penalty in range apply.
 *   status          kind active. "rounds" (1+: the target's own turns, ending after it
 *                   acts; the turn it is cast on a stack's own turn is not counted) and
 *                   any of "attack", "defense", "speed", "move", "damage_pct". Lands on
 *                   the target stack (enemy / friend / self). "radius" (default 0) also
 *                   takes every stack of the target's side within that many hexes of it;
 *                   targeting none needs "affects": friends | foes and a radius (around
 *                   the caster). The same ability cast again refreshes, never stacks;
 *                   different statuses follow the aura rule (strongest each way).
 *   place_obstacle  targeting empty_hex. "obstacle": a combat_layouts.json obstacle kind
 *                   (its hp and opacity; or give "hp" 1+ and "opaque" here), "shape":
 *                   single | line, "length" (line: that many hexes down the target's
 *                   column, the target hex first, then alternately below and above it;
 *                   hexes off the field or already held are skipped).
 *   clear_obstacle  targeting obstacle: the obstacle on the target hex is removed.
 *   push / pull     targeting enemy or friend. "distance" (1+): the stack is moved that
 *                   many hexes along the line from the caster through it (push) or
 *                   toward the caster (pull). It stops in front of the first hex that is
 *                   off the field, an obstacle or a living stack; nothing is damaged. A
 *                   stack that could not move a single hex is not a legal target. Forced
 *                   movement draws no reaction shots and no opportunity strikes.
 *   opportunity_strike   kind passive: once per round, strike an enemy stack that steps
 *                   out of reach (before the step, no retaliation).
 * Not built: hazard hexes (extra movement cost) and strike variants.
 *
 * ── data/sc_classes.json ────────────────────────────────────────────────────
 * { "classes": [ {
 *     "id": "cruth_defender",        required, unique, and not a units.json id
 *     "faction": "cruths",           required
 *     "style": "defender",           defender | changer | booster | displacer: how it plays.
 *                                    A style is not a class: each faction has its own class
 *                                    (name, stats, abilities, tree) of a style, and nothing
 *                                    in the rules depends on the style
 *     "name": "Shieldbearer",        required
 *     "title": "", "description": "",
 *     "stats": {"attack", "defense", "minDamage", "maxDamage", "hitPoints", "speed",
 *               "moveRange", "shots", "attackType"},        required: hitPoints 1+
 *     "growth": {"hitPoints", "attack", "defense", "damage"},   per level above 1
 *     "cost": {"Gold": 600},         hire price (resource names as in units.json)
 *     "upkeep": 100,                 wage scale, as a unit's "upkeep"
 *     "max_level": 5,                default: the highest level in the tree
 *     "tree": [                      one node per level at most
 *       {"level": 1, "abilities": ["guard_aura"], "stats": {"defense": 1}},
 *       {"level": 2, "choice": [     exactly two options
 *          {"id": "wall", "name": "...", "description": "...", "abilities": [...], "stats": {...}},
 *          {"id": "ward", ...} ]},
 *       {"level": 3, "requires": "wall", "abilities": [...]}   only with that branch chosen
 *     ]
 * } ] }
 * Node / option "stats": attack, defense, damage, hitPoints, speed (added to the
 * character). A character in battle = class + level + the branch chosen at every
 * choice node up to that level (buildScUnit).
 */

// Stat changes an aura or a status gives. damagePct is on damage dealt.
struct StatMods {
    int attack = 0, defense = 0, speed = 0, move = 0, damagePct = 0;
    bool any() const { return attack || defense || speed || move || damagePct; }
    bool harms() const { return attack < 0 || defense < 0 || speed < 0 || move < 0 || damagePct < 0; }
    bool helps() const { return attack > 0 || defense > 0 || speed > 0 || move > 0 || damagePct > 0; }
};

// "Strongest applies": per stat, the best bonus plus the worst penalty seen.
struct StatPool {
    StatMods best, worst;
    void add(const StatMods& m);
    StatMods total() const;
};

struct AbilityEffect {
    enum class Type { Aura, Status, PlaceObstacle, ClearObstacle, Push, Pull, OpportunityStrike };
    enum class Shape { Single, Line };
    Type     type = Type::Status;
    int      minLevel = 1;
    StatMods mods;                 // aura, status
    int      radius = 0;           // aura; status (area around the target)
    bool     foes = false;         // aura: affects foes; status with targeting none: lands on foes
    int      rounds = 0;           // status
    std::string obstacle;          // place_obstacle: kind id
    int      hp = 0;
    bool     opaque = true;
    Shape    shape = Shape::Single;
    int      length = 1;
    int      distance = 0;         // push, pull
};

struct AbilityDef {
    enum class Kind { Active, Passive, Aura };
    enum class Target { None, Self, Enemy, Friend, EmptyHex, Obstacle };
    std::string id, name, description;
    Kind   kind = Kind::Active;
    Target target = Target::None;
    int    range = 0;
    int    cooldown = 0;
    bool   unengaged = false;
    bool   endsTurn = true;
    int    rollDie = 0, rollSuccess = 0;
    std::vector<AbilityEffect> effects;

    bool has(AbilityEffect::Type t) const {
        for (const auto& e : effects) if (e.type == t) return true;
        return false;
    }
    static const char* kindName(Kind k);
    static const char* targetName(Target t);
};

// What an aura ability gives a carrier of `level`: per stat the strongest bonus
// plus the strongest penalty of its aura effects open at that level (the rule
// auras follow in battle), its widest radius, and whom it reaches.
struct AuraSummary {
    StatMods mods;
    int  radius = 0;
    bool friends = false, foes = false;
    const char* affects() const { return friends && foes ? "both" : foes ? "foes" : "friends"; }
};
AuraSummary auraSummary(const AbilityDef& def, int level);

// Every ability by id. Pointers into a book stay valid while the book lives
// (CombatUnit::abilities points here: the book must outlive the battle).
class AbilityBook {
public:
    const AbilityDef* find(const std::string& id) const;
    // False (nothing changes) if the id is already taken, unless `replace`.
    bool add(AbilityDef def, bool replace = false);
    const std::map<std::string, AbilityDef>& all() const { return m_defs; }

    // The abilities units.json has always named by tag (binding_thread,
    // opportunity_strike), as definitions: what a battle uses when there is no
    // abilities file, and what an abilities file may redefine by id.
    static const AbilityBook& builtin();
    // A unit's units.json "aura": {radius, defense} as an aura ability.
    static const AbilityDef* unitAura(int radius, int defense);

private:
    std::map<std::string, AbilityDef> m_defs;
};

struct SCClassDef {
    struct Grant {
        std::vector<std::string> abilities;
        int attack = 0, defense = 0, damage = 0, hitPoints = 0, speed = 0;
    };
    struct Option { std::string id, name, description; Grant grant; };
    struct Node {
        int level = 1;
        std::string needsBranch;        // "requires": the branch id this node needs ("" = always)
        Grant grant;
        std::vector<Option> choice;     // empty, or exactly two
    };
    std::string id, faction, style, name, description;
    UnitType unit;                      // base stats, growth, cost and upkeep as a companion unit
    int maxLevel = 1;
    std::vector<Node> tree;

    static bool knownStyle(const std::string& t) {
        return t == "defender" || t == "changer" || t == "booster" || t == "displacer";
    }
};

// Parse an abilities file into `book` (ids already there are redefined).
// `kinds`: obstacle kinds for place_obstacle (nullptr = effects must give hp).
// `file` is the name errors carry. nullopt = success.
std::optional<std::string> parseAbilities(const std::string& text, const std::string& file,
                                          const std::map<std::string, ObstacleKind>* kinds, AbilityBook& book);

// Parse a classes file; every ability a tree names must be in `book`.
std::optional<std::string> parseScClasses(const std::string& text, const std::string& file,
                                          const AbilityBook& book, std::map<std::string, SCClassDef>& out);

struct CombatUnit;
// The character as it stands in battle: level growth, the tree's grants up to
// `level`, the options in `branches` (ids). An error names what is wrong: a level
// out of range, a choice left open, an unknown or unreachable branch. It is
// written for a player, in names ("Tarian at level 2 needs a path: Far Shield or
// Baleful Paint."); `detail` (if given) receives the same in ids, for logs and
// tests ("class 'cruth_defender': level 2 needs a branch: far_shield or baleful").
std::optional<std::string> buildScUnit(const SCClassDef& cls, int level, const std::vector<std::string>& branches,
                                       bool player, const AbilityBook& book, CombatUnit& out, std::string* detail = nullptr);
