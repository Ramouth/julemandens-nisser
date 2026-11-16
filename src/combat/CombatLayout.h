#pragma once
#include "hex/HexCoord.h"
#include "world/ArmyRule.h"
#include <map>
#include <optional>
#include <string>
#include <vector>

/*
 * ObstacleKind — a kind of battlefield obstacle (data/combat_layouts.json
 * "obstacle_kinds"): trees from the layout, barricades and stakes the player
 * builds. Every obstacle blocks movement; an opaque one also blocks shots.
 * Any stack can attack one (see CombatEngine::canAttackObstacle); at 0 hit
 * points it is gone. hp 0 = cannot be destroyed (only fieldworks placed
 * without data, which the connectivity guard keeps from walling anyone in).
 */
struct ObstacleKind {
    std::string id;
    int  hp     = 0;
    bool opaque = true;
};

/*
 * CombatLayout — the shape of one battle (data/combat_layouts.json "layouts").
 * Cells in the file are offset [col, row] (CombatMap); here they are axial.
 *
 *   width, height   grid size
 *   obstacles       terrain obstacles from the start ({cell, kind}; the
 *                   kind's hit points and opacity are copied in on load)
 *   playerZone      where the player deploys and may move units before the
 *                   battle starts, in placement preference order: companions
 *                   take the first cells, troops wall them in (front first)
 *   enemyZone       where the enemy starts, same order rules
 *   fieldworkZone   where barricades and stakes may be built (default: playerZone)
 *   firstMove       who acts first in round one: normal (initiative),
 *                   enemy_first (an ambush), player_first
 *   symmetric       the layout claims to be even-handed; a claim that does not
 *                   hold is a load error (symmetryProblem)
 *
 * "field" (CombatLayout::field()) is the open 11 × 5 battle every encounter
 * fought before layouts existed: cols 0-1 vs cols 9-10, fieldworks in cols 2-4.
 */
struct CombatLayout {
    enum class FirstMove { Normal, EnemyFirst, PlayerFirst };
    struct Obstacle { HexCoord cell; std::string kind; int hp = 0; bool opaque = true; };   // hp, opaque: from its kind

    std::string id = "field";
    std::string name;      // "name" in the file: what a setup screen calls it ("" = the id)
    int width  = 11;
    int height = 5;
    std::vector<Obstacle> obstacles;
    std::vector<HexCoord> playerZone, enemyZone, fieldworkZone;
    FirstMove firstMove = FirstMove::Normal;
    // "symmetric": true in the file = a promise that neither start zone is
    // better (a skirmish field), checked on load: see symmetryProblem().
    bool symmetric = false;

    // Most pieces one side brings (ArmyRule): every zone holds that many.
    static constexpr int MAX_STACKS = ArmyRule::SLOTS;

    static CombatLayout field();
    static const char* firstMoveName(FirstMove f);
};

/*
 * FieldSymmetry — the one symmetry of a width × height field that exchanges
 * its left and right halves (the hex grid allows exactly one per size):
 *   odd width    a mirror: column c <-> width-1-c, same row
 *   even width   a half turn about the centre: column c <-> width-1-c and
 *                row r <-> height-1-r (odd and even columns sit half a hex
 *                apart, so a plain mirror does not land on hexes)
 * Any height works with either. A layout is fair to both sides when this
 * carries one start zone onto the other (see "symmetric" in CombatLayout).
 * The engine reads the enemy side through it wherever a rule goes by
 * direction order, so the two sides stand and walk as each other's images.
 */
struct FieldSymmetry {
    static bool isMirror(int width) { return width % 2 == 1; }
    static HexCoord image(int width, int height, HexCoord cell);
    // The direction (HexCoord::neighbor index) a step in `dir` becomes.
    static int imageDir(int width, int dir) {
        static constexpr int mirror[6] = {4, 3, 2, 1, 0, 5};
        dir = ((dir % 6) + 6) % 6;
        return isMirror(width) ? mirror[dir] : (dir + 3) % 6;
    }
};

// Every layout of data/combat_layouts.json, and the obstacle kinds they use.
struct CombatLayouts {
    std::map<std::string, ObstacleKind> kinds;
    std::vector<CombatLayout> layouts;
    const CombatLayout* find(const std::string& id) const;
    const ObstacleKind* kind(const std::string& id) const;
};

// A layout's problems, or nullopt: in bounds, zones big enough for MAX_STACKS,
// on open hexes and apart, known obstacle kinds, every open hex connected.
std::optional<std::string> validateCombatLayout(const CombatLayout& layout,
                                                const std::map<std::string, ObstacleKind>& kinds);

// What keeps a layout from being its own image under FieldSymmetry, or nullopt:
// the enemy zone must be the player zone's image hex for hex in the same order
// (placement goes by zone order), the obstacles must be their own image (the
// same kind on both hexes), the fieldwork zone must be its own image (shared
// ground) or share no hex with it (the player side's; the other side's is its
// image), and first_move must be normal.
// Every error starts "combat layout '<id>': not symmetric: ".
std::optional<std::string> symmetryProblem(const CombatLayout& layout);

// Parse (and validate) the file's JSON text. nullopt = success.
std::optional<std::string> parseCombatLayouts(const std::string& text, CombatLayouts& out);
