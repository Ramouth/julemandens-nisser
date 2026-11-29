#include "CombatEngine.h"
#include "core/Random.h"
#include <algorithm>
#include <iostream>
#include <queue>
#include <unordered_map>
#include <unordered_set>
#include <climits>

CombatEngine::CombatEngine(CombatArmy player, CombatArmy enemy, int initiativeDie,
                           std::optional<uint32_t> seed, const CombatLayout& layout,
                           const AbilityBook* abilities)
    : m_layoutId(layout.id)
    , m_playerZone(layout.playerZone)
    , m_enemyZone(layout.enemyZone)
    , m_fieldworkZone(layout.fieldworkZone)
    , m_firstMove(layout.firstMove)
    , m_player(std::move(player))
    , m_enemy(std::move(enemy))
    , m_map(layout.width, layout.height)
    , m_rng(std::random_device{}())
    , m_aiRng(std::random_device{}())
{
    if (seed) setSeed(*seed);
    // Initiative has its own random stream so rolls never shift damage or AI dice.
    std::mt19937 initiativeRng(seed ? (*seed ^ 0x85EBCA6Bu) : std::random_device{}());
    if (initiativeDie > 0) {
        UniformInt<int> roll(1, initiativeDie);
        for (auto* army : {&m_player, &m_enemy})
            for (auto& unit : army->stacks)
                if (!unit.isDead()) unit.initiativeRoll = roll(initiativeRng);
        // Rolled after the stacks' dice, so a seed's rolls are what they always were.
        m_tieCoin = UniformInt<int>(0, 1)(initiativeRng) == 1;
    }
    for (const auto& o : layout.obstacles)
        if (m_map.inBounds(o.cell) && !obstacleAt(o.cell))
            m_obstacles.push_back({o.cell, o.kind, o.opaque, o.hp, o.hp, false});
    placeArmies();
    bindAbilities(abilities ? *abilities : AbilityBook::builtin());
    for (const auto& unit : m_player.stacks) m_stats.player.push_back({unit.count});
    for (const auto& unit : m_enemy.stacks)  m_stats.enemy.push_back({unit.count});
    refreshAuras();
    buildQueue();
    std::cout << "[CombatEngine] Round 1 start — "
              << m_queue.size() << " stacks in initiative order\n";
    // Catch degenerate cases (empty army passed in) before any action is taken.
    checkWinCondition();
    // Award per-turn XP to the first active unit (if SC).
    if (!isOver() && !m_queue.empty()) {
        TurnSlot& first = m_queue[m_turn];
        CombatUnit& firstUnit = first.isPlayer ? m_player.stacks[first.stackIndex]
                                               : m_enemy.stacks[first.stackIndex];
        awardScXp(firstUnit, first, firstUnit.perTurnXp);
        rollMadness(first);
    }
}

void CombatEngine::setSeed(uint32_t seed) {
    m_rng.seed(seed);
    m_aiRng.seed(seed ^ 0x9E3779B9u);
}

const CombatEngine::Obstacle* CombatEngine::obstacleAt(HexCoord cell) const {
    for (const auto& o : m_obstacles) if (o.cell == cell) return &o;
    return nullptr;
}

std::vector<CombatEngine::Obstacle> CombatEngine::fieldworks() const {
    std::vector<Obstacle> out;
    for (const auto& o : m_obstacles) if (o.fieldwork) out.push_back(o);
    return out;
}

std::unordered_set<HexCoord> CombatEngine::blockedHexes(const CombatUnit* except) const {
    std::unordered_set<HexCoord> out;
    for (const auto& o : m_obstacles) out.insert(o.cell);
    for (const auto* army : {&m_player, &m_enemy})
        for (const auto& s : army->stacks)
            if (!s.isDead() && &s != except) out.insert(s.pos);
    return out;
}

bool CombatEngine::placeFieldwork(HexCoord cell, bool opaque) {
    return placeFieldwork(cell, ObstacleKind{opaque ? "barricade" : "stakes", 0, opaque});
}

bool CombatEngine::placeFieldwork(HexCoord cell, const ObstacleKind& kind) {
    if (!m_map.inBounds(cell) || obstacleAt(cell)
        || std::find(m_fieldworkZone.begin(), m_fieldworkZone.end(), cell) == m_fieldworkZone.end()) return false;
    for (const auto* army : {&m_player, &m_enemy})
        for (const auto& unit : army->stacks)
            if (!unit.isDead() && unit.pos == cell) return false;
    m_obstacles.push_back({cell, kind.id, kind.opaque, kind.hp, kind.hp, true});
    // Leave every open hex connected, so a fortification cannot make a battle unwinnable.
    const auto all = m_map.allHexes();
    std::unordered_set<HexCoord> reached;
    std::queue<HexCoord> frontier;
    for (const auto& h : all) if (!obstacleAt(h)) { frontier.push(h); reached.insert(h); break; }
    while (!frontier.empty()) {
        const auto at = frontier.front(); frontier.pop();
        for (int d = 0; d < 6; ++d) {
            const auto next = at.neighbor(d);
            if (!m_map.inBounds(next) || obstacleAt(next) || reached.count(next)) continue;
            reached.insert(next); frontier.push(next);
        }
    }
    if (reached.size() + m_obstacles.size() != all.size()) {
        m_obstacles.pop_back(); return false;
    }
    return true;
}

bool CombatEngine::removeFieldwork(HexCoord cell) {
    auto it = std::find_if(m_obstacles.begin(), m_obstacles.end(),
                           [&](const Obstacle& o) { return o.cell == cell && o.fieldwork; });
    if (it == m_obstacles.end()) return false;
    m_obstacles.erase(it);
    return true;
}

bool CombatEngine::clearTerrainSight(HexCoord from, HexCoord to) const {
    for (int nudge : {1, -1}) {
        const auto line = from.lineTo(to, nudge);
        bool clear = true;
        for (size_t i = 1; i + 1 < line.size() && clear; ++i) {
            const Obstacle* o = obstacleAt(line[i]);
            clear = !(o && o->opaque);
        }
        if (clear) return true;
    }
    return false;
}

// ── Obstacle attacks ──────────────────────────────────────────────────────────

std::vector<HexCoord> CombatEngine::obstacleAttackHexes(HexCoord cell) const {
    std::vector<HexCoord> out;
    if (isOver()) return out;
    const Obstacle* o = obstacleAt(cell);
    if (!o || o->maxHp <= 0) return out;
    const CombatUnit& actor = activeUnit();
    if (actor.pos.distanceTo(cell) == 1) out.push_back(actor.pos);
    if (canShoot(actor)) return out;   // shooters with ammo shoot, they do not walk and strike
    for (const HexCoord& h : reachableTiles())
        if (h.distanceTo(cell) == 1) out.push_back(h);
    return out;
}

bool CombatEngine::canAttackObstacle(HexCoord cell) const {
    if (isOver() || hasPendingChoice()) return false;
    const Obstacle* o = obstacleAt(cell);
    if (!o || o->maxHp <= 0) return false;
    const CombatUnit& actor = activeUnit();
    if (canShoot(actor)) return clearTerrainSight(actor.pos, cell);
    return !obstacleAttackHexes(cell).empty();
}

bool CombatEngine::canAttackObstacleFrom(HexCoord from, HexCoord cell) const {
    if (!canAttackObstacle(cell)) return false;
    const CombatUnit& actor = activeUnit();
    if (from == actor.pos && canShoot(actor)) return true;
    for (const HexCoord& h : obstacleAttackHexes(cell)) if (h == from) return true;
    return false;
}

std::vector<HexCoord> CombatEngine::attackableObstacles() const {
    std::vector<HexCoord> out;
    for (const auto& o : m_obstacles) if (canAttackObstacle(o.cell)) out.push_back(o.cell);
    return out;
}

bool CombatEngine::doAttackObstacle(HexCoord cell) {
    if (!canAttackObstacle(cell)) return false;
    const CombatUnit& actor = activeUnit();
    if (canShoot(actor)) return doAttackObstacleFrom(actor.pos, cell);
    // The shortest walk to a hex next to it.
    HexCoord best = actor.pos;
    size_t bestLen = SIZE_MAX;
    for (const HexCoord& h : obstacleAttackHexes(cell)) {
        const size_t len = h == actor.pos ? 0 : walkTo(actor, h).size();
        if (len < bestLen) { bestLen = len; best = h; }
    }
    return doAttackObstacleFrom(best, cell);
}

bool CombatEngine::doAttackObstacleFrom(HexCoord from, HexCoord cell) {
    if (!canAttackObstacleFrom(from, cell)) return false;
    if (from != activeUnit().pos && !arrive(from, {})) { advance(); return true; }   // cut down on the way
    resolveObstacleAttack(cell);
    return true;
}

bool CombatEngine::doAttackObstacleAlong(const std::vector<HexCoord>& route, HexCoord cell) {
    if (route.empty()) return doAttackObstacleFrom(activeUnit().pos, cell);
    if (!isLegalRoute(route) || !canAttackObstacleFrom(route.back(), cell)) return false;
    if (arrive(route.back(), route)) resolveObstacleAttack(cell);
    else advance();
    return true;
}

// static
DamageRange CombatEngine::obstacleDamage(const CombatUnit& attacker, bool melee) {
    DamageRange out;
    if (attacker.isDead()) return out;
    const double curse = attacker.damageFactor();
    const double half = melee && meleePenalty(attacker) ? 0.5 : 1.0;
    const int n = attacker.count, bonus = attacker.damageBonus;
    out.min = std::max(1, static_cast<int>(n * (attacker.type->minDamage + bonus) * curse * half));
    out.max = std::max(1, static_cast<int>(n * (attacker.type->maxDamage + bonus) * curse * half));
    out.avg = std::max(1.0, n * (0.5 * (attacker.type->minDamage + attacker.type->maxDamage) + bonus) * curse * half);
    return out;
}

void CombatEngine::resolveObstacleAttack(HexCoord cell) {
    TurnSlot& slot = m_queue[m_turn];
    CombatUnit& attacker = slot.isPlayer ? m_player.stacks[slot.stackIndex] : m_enemy.stacks[slot.stackIndex];
    auto it = std::find_if(m_obstacles.begin(), m_obstacles.end(), [&](const Obstacle& o) { return o.cell == cell; });
    if (it == m_obstacles.end() || attacker.isDead()) { advance(); return; }
    const bool ranged = canShoot(attacker) && attacker.pos.distanceTo(cell) > 1;
    if (ranged) --attacker.shotsLeft;
    CombatEvent ev;
    ev.type       = CombatEvent::Type::ObstacleAttacked;
    ev.isPlayer   = slot.isPlayer;
    ev.stackIndex = slot.stackIndex;
    ev.from       = attacker.pos;
    ev.to         = cell;
    ev.ranged     = ranged;
    m_events.push_back(ev);
    // The creatures' own damage roll: an obstacle has no defence and no bodies to kill.
    UniformInt<int> roll(attacker.type->minDamage, attacker.type->maxDamage);
    int base = 0;
    for (int i = 0; i < attacker.count; ++i) base += roll(m_rng) + attacker.damageBonus;
    int damage = static_cast<int>(base * attacker.damageFactor());
    if (!ranged && meleePenalty(attacker)) damage /= 2;
    damage = std::max(1, damage);
    it->hp = std::max(0, it->hp - damage);
    CombatEvent hit;
    hit.type       = CombatEvent::Type::ObstacleDamaged;
    hit.isPlayer   = slot.isPlayer;
    hit.stackIndex = slot.stackIndex;
    hit.to         = cell;
    hit.damage     = damage;
    hit.remaining  = it->hp;
    m_events.push_back(hit);
    std::cout << "[CombatEngine] " << attacker.type->name << (ranged ? " shoots" : " strikes") << " the "
              << it->kind << " for " << damage << " (" << it->hp << " hp left)\n";
    if (it->hp == 0) {
        m_thisTurn.broken.push_back(*it);
        m_obstacles.erase(it);
    }
    advance();
}

// ── Deployment ────────────────────────────────────────────────────────────────

bool CombatEngine::canPlaceUnit(bool isPlayer, int stackIdx, HexCoord cell) const {
    if (isOver() || battleStarted()) return false;
    const auto& own = isPlayer ? m_player.stacks : m_enemy.stacks;
    const auto& zone = isPlayer ? m_playerZone : m_enemyZone;
    if (stackIdx < 0 || stackIdx >= static_cast<int>(own.size()) || own[stackIdx].isDead())
        return false;
    if (std::find(zone.begin(), zone.end(), cell) == zone.end() || obstacleAt(cell)) return false;
    for (const auto& s : isPlayer ? m_enemy.stacks : m_player.stacks) if (!s.isDead() && s.pos == cell) return false;
    return true;
}

bool CombatEngine::placeUnit(bool isPlayer, int stackIdx, HexCoord cell) {
    if (!canPlaceUnit(isPlayer, stackIdx, cell)) return false;
    auto& own = isPlayer ? m_player.stacks : m_enemy.stacks;
    CombatUnit& unit = own[stackIdx];
    for (auto& other : own)
        if (&other != &unit && !other.isDead() && other.pos == cell) other.pos = unit.pos;   // swap places
    unit.pos = cell;
    refreshAuras();
    return true;
}

// ── Queries ───────────────────────────────────────────────────────────────────

const CombatUnit& CombatEngine::activeUnit() const {
    const TurnSlot& slot = m_queue[m_turn];
    return slot.isPlayer ? m_player.stacks[slot.stackIndex]
                         : m_enemy.stacks[slot.stackIndex];
}

std::vector<HexCoord> CombatEngine::reachableTiles() const {
    if (isOver()) return {};
    return reachableFor(activeUnit());
}

std::vector<HexCoord> CombatEngine::walkTo(const CombatUnit& unit, HexCoord to) const {
    const std::unordered_set<HexCoord> occupied = blockedHexes(&unit);
    std::queue<HexCoord> frontier;
    std::unordered_map<HexCoord, HexCoord> previous{{unit.pos, unit.pos}};
    frontier.push(unit.pos);
    while (!frontier.empty() && !previous.count(to)) {
        const HexCoord at = frontier.front();
        frontier.pop();
        for (int dir = 0; dir < 6; ++dir) {
            const HexCoord nb = at.neighbor(dir);
            if (!m_map.inBounds(nb) || occupied.count(nb) || previous.count(nb)) continue;
            previous[nb] = at;
            frontier.push(nb);
        }
    }
    std::vector<HexCoord> path;
    if (!previous.count(to)) return path;
    for (HexCoord c = to; c != unit.pos; c = previous.at(c)) path.push_back(c);
    std::reverse(path.begin(), path.end());
    return path;
}

std::vector<HexCoord> CombatEngine::reachableFor(const CombatUnit& unit) const {

    // Build a set of all occupied hexes (any living stack, friend or foe).
    // A unit cannot move through or onto an occupied hex.
    std::unordered_set<HexCoord> occupied = blockedHexes();
    occupied.erase(unit.pos);

    // BFS flood-fill up to moveRange steps from the unit's current position.
    // State: (hex, steps_used).  We never step onto an occupied hex.
    struct Node { HexCoord hex; int steps; };
    std::queue<Node> frontier;
    std::unordered_set<HexCoord> visited;

    frontier.push({ unit.pos, 0 });
    visited.insert(unit.pos);

    std::vector<HexCoord> result;

    while (!frontier.empty()) {
        auto [hex, steps] = frontier.front();
        frontier.pop();

        if (steps >= unit.effectiveMove()) continue;

        for (int dir = 0; dir < 6; ++dir) {
            HexCoord nb = hex.neighbor(dir);
            if (!m_map.inBounds(nb)) continue;
            if (visited.count(nb)) continue;
            visited.insert(nb);

            if (occupied.count(nb)) continue;  // blocked — cannot enter or pass through

            result.push_back(nb);
            frontier.push({ nb, steps + 1 });
        }
    }
    return result;
}

std::vector<HexCoord> CombatEngine::attackableTiles() const {
    if (isOver()) return {};
    const CombatUnit& unit = activeUnit();
    const auto& enemies = unit.isPlayer ? m_enemy.stacks : m_player.stacks;
    std::vector<HexCoord> result;
    for (int i = 0; i < static_cast<int>(enemies.size()); ++i)
        if (canAttack(i)) result.push_back(enemies[i].pos);
    return result;
}

bool CombatEngine::isEngaged(const CombatUnit& u) const {
    const auto& foes = u.isPlayer ? m_enemy.stacks : m_player.stacks;
    for (const auto& f : foes)
        if (!f.isDead() && f.pos.distanceTo(u.pos) == 1) return true;
    return false;
}

bool CombatEngine::canShoot(const CombatUnit& u) const {
    return u.type->isRanged() && u.shotsLeft > 0 && !isEngaged(u);
}

std::vector<HexCoord> CombatEngine::attackHexesFor(int targetIndex) const {
    std::vector<HexCoord> out;
    if (isOver()) return out;
    const CombatUnit& actor = activeUnit();
    const auto& enemies = actor.isPlayer ? m_enemy.stacks : m_player.stacks;
    if (targetIndex < 0 || targetIndex >= static_cast<int>(enemies.size())) return out;
    const CombatUnit& target = enemies[targetIndex];
    if (target.isDead()) return out;
    if (actor.pos.distanceTo(target.pos) == 1) out.push_back(actor.pos);
    if (canShoot(actor)) return out;
    for (const HexCoord& h : reachableTiles())
        if (h.distanceTo(target.pos) == 1) out.push_back(h);
    return out;
}

bool CombatEngine::canAttackFrom(HexCoord from, int targetIndex) const {
    if (isOver()) return false;
    const CombatUnit& actor = activeUnit();
    const auto& enemies = actor.isPlayer ? m_enemy.stacks : m_player.stacks;
    if (targetIndex < 0 || targetIndex >= static_cast<int>(enemies.size())) return false;
    if (enemies[targetIndex].isDead()) return false;
    if (from == actor.pos && canShoot(actor)) return clearTerrainSight(from, enemies[targetIndex].pos);
    for (const HexCoord& h : attackHexesFor(targetIndex))
        if (h == from) return true;
    return false;
}

HexCoord CombatEngine::bestAttackHex(int targetIndex) const {
    const CombatUnit& actor = activeUnit();
    if (canShoot(actor)) return actor.pos;
    const auto hexes = attackHexesFor(targetIndex);
    if (hexes.empty()) return actor.pos;
    if (hexes.front() == actor.pos) return actor.pos;   // already adjacent: stay
    const auto& enemies = actor.isPlayer ? m_enemy.stacks : m_player.stacks;
    std::vector<CombatUnit> friends = actor.isPlayer ? m_player.stacks : m_enemy.stacks;
    const int self = currentTurn().stackIndex;
    // Walking distance from the actor over free hexes (BFS, same rules as reachableTiles).
    const std::unordered_set<HexCoord> occupied = blockedHexes();
    std::unordered_map<HexCoord, int> dist{{actor.pos, 0}};
    std::queue<HexCoord> frontier;
    frontier.push(actor.pos);
    while (!frontier.empty()) {
        HexCoord h = frontier.front(); frontier.pop();
        for (int dir = 0; dir < 6; ++dir) {
            HexCoord n = h.neighbor(dir);
            if (!m_map.inBounds(n) || occupied.count(n) || dist.count(n)) continue;
            dist[n] = dist[h] + 1;
            frontier.push(n);
        }
    }
    HexCoord best = hexes.front();
    int bestKey = INT_MAX;
    for (const HexCoord& h : hexes) {
        friends[self].pos = h;
        const bool pin = isFlanked(enemies[targetIndex], friends);
        const int key = (pin ? 0 : 1000) + (dist.count(h) ? dist[h] : 999);
        if (key < bestKey) { bestKey = key; best = h; }
    }
    return best;
}

// ── Movement ──────────────────────────────────────────────────────────────────

bool CombatEngine::canMoveTo(HexCoord dest) const {
    if (isOver()) return false;
    const auto reachable = reachableTiles();
    for (const auto& h : reachable)
        if (h == dest) return true;
    return false;
}

void CombatEngine::doMove(HexCoord dest) {
    TurnSlot& slot = m_queue[m_turn];
    CombatUnit& actor = slot.isPlayer ? m_player.stacks[slot.stackIndex]
                                      : m_enemy.stacks[slot.stackIndex];
    std::cout << "[CombatEngine] " << actor.type->name
              << " moves " << actor.pos.q << "," << actor.pos.r
              << " → " << dest.q << "," << dest.r << "\n";

    arrive(dest, {});
    advance();
}

bool CombatEngine::isLegalRoute(const std::vector<HexCoord>& route) const {
    if (isOver() || route.empty()) return false;
    const CombatUnit& actor = activeUnit();
    if (static_cast<int>(route.size()) > actor.effectiveMove()) return false;
    const std::unordered_set<HexCoord> occupied = blockedHexes();
    std::unordered_set<HexCoord> seen{actor.pos};
    HexCoord last = actor.pos;
    for (const HexCoord& h : route) {
        if (last.distanceTo(h) != 1 || !m_map.inBounds(h) || occupied.count(h) || seen.count(h))
            return false;
        seen.insert(h);
        last = h;
    }
    return true;
}

bool CombatEngine::doMoveAlong(const std::vector<HexCoord>& route) {
    if (!isLegalRoute(route)) return false;
    arrive(route.back(), route);
    advance();
    return true;
}

bool CombatEngine::doAttackAlong(const std::vector<HexCoord>& route, int targetIndex) {
    if (route.empty()) {
        if (!canAttackFrom(activeUnit().pos, targetIndex)) return false;
        resolveAttack(targetIndex);
        return true;
    }
    if (!isLegalRoute(route) || !canAttackFrom(route.back(), targetIndex)) return false;
    m_strikeOrigin = activeUnit().pos;
    if (arrive(route.back(), route)) resolveAttack(targetIndex);
    else { m_strikeOrigin.reset(); advance(); }   // shot down on the way in
    return true;
}

bool CombatEngine::doAttackAt(HexCoord targetHex) {
    if (isOver()) return false;

    const CombatUnit& actor = activeUnit();
    auto& enemies = actor.isPlayer ? m_enemy.stacks : m_player.stacks;

    for (int i = 0; i < static_cast<int>(enemies.size()); ++i) {
        if (!enemies[i].isDead() && enemies[i].pos == targetHex) {
            doAttack(i);
            return true;
        }
    }
    return false;
}

// ── Actions ───────────────────────────────────────────────────────────────────

void CombatEngine::doAttack(int targetIndex) {
    if (isOver()) return;
    if (canAttack(targetIndex)) {
        doAttackFrom(bestAttackHex(targetIndex), targetIndex);
        return;
    }
    resolveAttack(targetIndex);   // unreachable: legacy strike in place
}

bool CombatEngine::doAttackFrom(HexCoord from, int targetIndex) {
    if (!canAttackFrom(from, targetIndex)) return false;
    m_strikeOrigin = activeUnit().pos;
    if (from != activeUnit().pos && !arrive(from, {})) {
        m_strikeOrigin.reset();
        advance();                         // shot down on the way in
        return true;
    }
    resolveAttack(targetIndex);
    return true;
}

void CombatEngine::resolveAttack(int targetIndex) {
    if (isOver()) return;
    resolveAttackOn(!currentTurn().isPlayer, targetIndex);
}

void CombatEngine::resolveAttackOn(bool targetIsPlayer, int targetIndex) {
    if (isOver()) return;

    TurnSlot& slot = m_queue[m_turn];
    CombatUnit& attacker = slot.isPlayer ? m_player.stacks[slot.stackIndex]
                                         : m_enemy.stacks[slot.stackIndex];
    auto& enemyStacks = targetIsPlayer ? m_player.stacks : m_enemy.stacks;
    const bool friendlyFire = targetIsPlayer == slot.isPlayer;   // a mad stack turns on its own

    // Bounds and liveness guard — silently ignore invalid or dead targets.
    if (targetIndex < 0 || targetIndex >= static_cast<int>(enemyStacks.size())) return;
    CombatUnit& target = enemyStacks[targetIndex];
    if (target.isDead() || &target == &attacker) return;

    // Determine if ranged: unit has shots, has ammo, and target is not adjacent
    bool isRanged = canShoot(attacker)
                    && attacker.pos.distanceTo(target.pos) > 1;
    if (isRanged) {
        --attacker.shotsLeft;
    }

    // Line of sight: a shot through another stack loses half its force.
    const bool blocked = isRanged && !hasLineOfSight(attacker.pos, target.pos);

    // Flanking / Pinned: target has attackers on two opposite hex sides.
    // Pinned units take 150% damage and lose their retaliation.
    const auto& friendlyStacks = slot.isPlayer ? m_player.stacks : m_enemy.stacks;
    bool pinned = !isRanged && !friendlyFire && isFlanked(target, friendlyStacks);
    if (pinned) {
        target.hasRetaliated = true;  // suppress retaliation before it fires
        std::cout << "[CombatEngine] " << target.type->name << " is PINNED — no retaliation, +50% damage\n";
    }

    // ── Attack event ─────────────────────────────────────────────────────────
    {
        CombatEvent ev;
        ev.type           = CombatEvent::Type::UnitAttacked;
        ev.isPlayer       = slot.isPlayer;
        ev.stackIndex     = slot.stackIndex;
        ev.targetIsPlayer = targetIsPlayer;
        ev.targetIndex    = targetIndex;
        ev.wasFlanked     = pinned;
        ev.blockedShot    = blocked;
        m_events.push_back(ev);
    }

    int damage = calcDamage(attacker, target, m_rng, !isRanged);
    if (pinned) damage = damage * 3 / 2;
    if (attacker.type->hasAbility("lone_wolf") && fightsAlone(friendlyStacks, slot.stackIndex, attacker.pos))
        damage = loneWolfDamage(damage);
    if (!isRanged && meleePenalty(attacker)) damage = std::max(1, damage / 2);   // shooter hand to hand
    if (blocked) damage = std::max(1, damage / 2);

    // Build attack-type annotation for the log.
    static const char* kAttackTypeNames[] = { "physical", "piercing", "magical" };
    const bool knife = !isRanged && attacker.type->hasAbility("witch_knife");
    const char* atName = knife ? "physical knife" : kAttackTypeNames[static_cast<int>(attacker.type->attackType)];
    int rawDef    = target.effectiveDefense();
    int reducedDef = knife ? rawDef : static_cast<int>(rawDef * (1.0f - attacker.type->defBypassRatio));

    const bool targetKilled = hitStack(targetIsPlayer, targetIndex, damage, !isRanged, &attacker);

    std::cout << "[CombatEngine] " << attacker.type->name
              << " attacks " << target.type->name
              << " for " << damage << " damage"
              << " [" << atName << " | effDef " << rawDef << "→" << reducedDef << "]"
              << " (" << target.count << " survivors)\n";

    if (targetKilled && !friendlyFire) {
        awardScXp(attacker, slot, attacker.killXp);   // kill XP if the attacker is an SC
        gainRenown(attacker);
    }

    // ── Melee retaliation ────────────────────────────────────────────────────
    if (!isRanged && !target.isDead() && !target.hasRetaliated
        && !attacker.type->hasAbility("no_retaliation")) {

        {
            CombatEvent ev;
            ev.type           = CombatEvent::Type::UnitAttacked;
            ev.isPlayer       = targetIsPlayer;   // retaliator
            ev.stackIndex     = targetIndex;
            ev.targetIsPlayer = slot.isPlayer;
            ev.targetIndex    = slot.stackIndex;
            ev.isRetaliation  = true;
            m_events.push_back(ev);
        }

        int retDamage = calcDamage(target, attacker, m_rng, true);
        if (meleePenalty(target)) retDamage = std::max(1, retDamage / 2);        // a shooter strikes back weakly
        target.hasRetaliated = true;
        if (hitStack(slot.isPlayer, slot.stackIndex, retDamage, true, &target) && !friendlyFire) gainRenown(target);

        std::cout << "[CombatEngine] " << target.type->name
                  << " retaliates for " << retDamage << " damage"
                  << " (" << attacker.type->name << ": " << attacker.count << " left)\n";
    }

    // Hit and run: back to where the walk began.
    if (m_strikeOrigin && !attacker.isDead() && attacker.type->hasAbility("strike_and_return")
        && *m_strikeOrigin != attacker.pos) {
        bool free = true;
        for (const auto* army : {&m_player, &m_enemy})
            for (const auto& s : army->stacks) free = free && (s.isDead() || s.pos != *m_strikeOrigin);
        if (free) {
            CombatEvent back;
            back.type       = CombatEvent::Type::UnitMoved;
            back.isPlayer   = slot.isPlayer;
            back.stackIndex = slot.stackIndex;
            back.from       = attacker.pos;
            back.to         = *m_strikeOrigin;
            back.path       = walkTo(attacker, *m_strikeOrigin);
            m_events.push_back(back);
            attacker.pos = *m_strikeOrigin;
            refreshAuras();
        }
    }
    m_strikeOrigin.reset();
    advance();
}

// ── Rabies ────────────────────────────────────────────────────────────────────

void CombatEngine::maybeBite(const CombatUnit* striker, bool targetIsPlayer, int targetIndex) {
    if (!striker || !isRabid(*striker) || !targetIsPlayer) return;
    CombatUnit& victim = m_player.stacks[targetIndex];
    if (victim.isDead() || victim.isSpecialCharacter || victim.bitten) return;
    if (UniformInt<int>(1, 100)(m_rng) > kBiteChance) return;
    victim.bitten = true;
    CombatEvent ev;
    ev.type           = CombatEvent::Type::Bitten;
    ev.isPlayer       = true;
    ev.stackIndex     = targetIndex;
    ev.targetIsPlayer = striker->isPlayer;
    ev.targetIndex    = static_cast<int>(striker - (striker->isPlayer ? m_player.stacks.data() : m_enemy.stacks.data()));
    m_events.push_back(ev);
    std::cout << "[CombatEngine] " << victim.type->name << " is bitten\n";
}

void CombatEngine::rollMadness(const TurnSlot& slot) {
    CombatUnit& unit = (slot.isPlayer ? m_player : m_enemy).stacks[slot.stackIndex];
    unit.mad = false;
    if (!unit.bitten || unit.isDead() || unit.isSpecialCharacter) return;
    if (UniformInt<int>(1, 100)(m_rng) > kMadnessChance) return;
    unit.mad = true;
    CombatEvent ev;
    ev.type       = CombatEvent::Type::Madness;
    ev.isPlayer   = slot.isPlayer;
    ev.stackIndex = slot.stackIndex;
    m_events.push_back(ev);
    std::cout << "[CombatEngine] " << unit.type->name << " goes mad\n";
}

bool CombatEngine::doMadTurn() {
    if (isOver() || hasPendingChoice() || !activeUnit().mad) return false;
    const TurnSlot slot = currentTurn();
    CombatUnit& actor = (slot.isPlayer ? m_player : m_enemy).stacks[slot.stackIndex];
    // The nearest living stack, friend or foe.
    bool victimSide = true;
    int victim = -1, nearest = INT_MAX;
    for (bool side : {true, false}) {
        const auto& stacks = side ? m_player.stacks : m_enemy.stacks;
        for (int i = 0; i < static_cast<int>(stacks.size()); ++i) {
            if (stacks[i].isDead() || &stacks[i] == &actor) continue;
            const int d = stacks[i].pos.distanceTo(actor.pos);
            if (d < nearest) { nearest = d; victimSide = side; victim = i; }
        }
    }
    if (victim < 0) { advance(); return true; }
    const HexCoord at = (victimSide ? m_player : m_enemy).stacks[victim].pos;
    if (nearest == 1 || (canShoot(actor) && clearTerrainSight(actor.pos, at))) {
        resolveAttackOn(victimSide, victim);
        return true;
    }
    // Walk next to it if it can (shortest walk), else as close as it can get.
    HexCoord best = actor.pos;
    int bestKey = INT_MAX;
    for (const HexCoord& h : reachableFor(actor)) {
        const int key = h.distanceTo(at) * 1000 + static_cast<int>(walkTo(actor, h).size());
        if (key < bestKey) { bestKey = key; best = h; }
    }
    if (best.distanceTo(at) >= nearest) { advance(); return true; }   // nowhere closer: it snarls in place
    const bool strike = best.distanceTo(at) == 1;
    if (!arrive(best, {})) { advance(); return true; }                // cut down on the way
    if (strike && !(victimSide ? m_player : m_enemy).stacks[victim].isDead()) resolveAttackOn(victimSide, victim);
    else advance();
    return true;
}

void CombatEngine::gainRenown(CombatUnit& victor) {
    if (victor.isDead()) return;
    if (victor.type->hasAbility("great_renown")) victor.renown += 2 * kRenownGain;
    else if (victor.type->hasAbility("renown"))  victor.renown += kRenownGain;
}

bool CombatEngine::fightsAlone(const std::vector<CombatUnit>& friends, int self, HexCoord at) {
    for (int j = 0; j < static_cast<int>(friends.size()); ++j)
        if (j != self && !friends[j].isDead() && friends[j].pos.distanceTo(at) == 1) return false;
    return true;
}

// static
bool CombatEngine::isFlanked(const CombatUnit& target,
                               const std::vector<CombatUnit>& attackers) {
    // Opposite-direction pairs on a hex grid: (0,3), (1,4), (2,5).
    // Pinned = at least one pair where both opposite neighbours are occupied
    // by a living attacker.
    for (int dir = 0; dir < 3; ++dir) {
        HexCoord sideA = target.pos.neighbor(dir);
        HexCoord sideB = target.pos.neighbor(dir + 3);
        bool hasA = false, hasB = false;
        for (const auto& s : attackers) {
            if (!s.isDead()) {
                if (s.pos == sideA) hasA = true;
                if (s.pos == sideB) hasB = true;
            }
        }
        if (hasA && hasB) return true;
    }
    return false;
}

// static
double CombatEngine::damageMultiplier(const CombatUnit& attacker, const CombatUnit& defender, bool melee) {
    // Effective attack and defense incorporate item bonuses.
    int effAtk = attacker.effectiveAttack();
    int effDef = defender.effectiveDefense();
    if (defender.isDefending)
        effDef += effDef / 4;

    // Attack-type armor bypass: Physical=0%, Piercing=50% (default), Magical=100%.
    // defBypassRatio is data-driven per unit so it can be tuned in units.json.
    int effDefReduced = effDef;
    if (attacker.type->defBypassRatio > 0.0f && !(melee && attacker.type->hasAbility("witch_knife")))
        effDefReduced = static_cast<int>(effDef * (1.0f - attacker.type->defBypassRatio));

    int diff = effAtk - effDefReduced;
    if (diff >= 0)
        return 1.0 + 0.05 * std::min(diff, 20);
    return std::max(0.3, 1.0 + 0.025 * diff);
}

// static
int CombatEngine::calcDamage(const CombatUnit& attacker, const CombatUnit& defender,
                              std::mt19937& rng, bool melee) {
    // Base damage roll: each creature in the stack rolls [minDmg, maxDmg],
    // then adds a flat per-creature bonus from equipped items.
    const bool knife = melee && attacker.type->hasAbility("witch_knife");
    UniformInt<int> dist(knife ? 4 : attacker.type->minDamage, knife ? 7 : attacker.type->maxDamage);
    int baseDmg = 0;
    for (int i = 0; i < attacker.count; ++i)
        baseDmg += dist(rng) + (knife ? std::max(0, attacker.scLevel - 1) : attacker.damageBonus);

    return std::max(1, static_cast<int>(baseDmg * damageMultiplier(attacker, defender, melee) * attacker.damageFactor()));
}

// static
DamageRange CombatEngine::damageRange(const CombatUnit& attacker, const CombatUnit& defender,
                                      bool pinned, bool melee) {
    DamageRange out;
    if (attacker.isDead()) return out;
    const double mult = damageMultiplier(attacker, defender, melee);
    const bool knife = melee && attacker.type->hasAbility("witch_knife");
    const double curseFactor = attacker.damageFactor();
    const int minimum = knife ? 4 : attacker.type->minDamage;
    const int maximum = knife ? 7 : attacker.type->maxDamage;
    const int bonus = knife ? std::max(0, attacker.scLevel - 1) : attacker.damageBonus;
    const int n = attacker.count;
    auto finish = [&](double base) {
        int dmg = std::max(1, static_cast<int>(base * mult * curseFactor));
        return pinned ? dmg * 3 / 2 : dmg;
    };
    out.min = finish(double(n) * (minimum + bonus));
    out.max = finish(double(n) * (maximum + bonus));
    const double avgBase = double(n) * (0.5 * (minimum + maximum) + bonus);
    out.avg = std::max(1.0, avgBase * mult * curseFactor) * (pinned ? 1.5 : 1.0);
    return out;
}

// static
DamageRange CombatEngine::meleeRange(const CombatUnit& attacker, const CombatUnit& defender, bool pinned) {
    DamageRange d = damageRange(attacker, defender, pinned, true);
    if (!meleePenalty(attacker)) return d;
    return {std::max(1, d.min / 2), std::max(1, d.max / 2), std::max(1.0, d.avg / 2)};
}

// static
int CombatEngine::killsFor(const CombatUnit& target, int damage) {
    CombatUnit copy = target;
    applyDamage(copy, damage);
    return target.count - copy.count;
}

bool CombatEngine::canCurse(int targetIndex) const {
    if (isOver()) return false;
    const auto& foes = activeUnit().isPlayer ? m_enemy.stacks : m_player.stacks;
    if (targetIndex < 0 || targetIndex >= static_cast<int>(foes.size()) || foes[targetIndex].isDead()) return false;
    return canUseAbility("binding_thread", foes[targetIndex].pos);
}

bool CombatEngine::doCurse(int targetIndex) {
    if (!canCurse(targetIndex)) return false;
    const auto& foes = activeUnit().isPlayer ? m_enemy.stacks : m_player.stacks;
    return useAbility("binding_thread", foes[targetIndex].pos);
}

// ── Abilities ─────────────────────────────────────────────────────────────────

void CombatEngine::bindAbilities(const AbilityBook& book) {
    for (auto* army : {&m_player, &m_enemy})
        for (auto& u : army->stacks) u.bindAbilities(book);
}

std::string CombatEngine::abilityBlocked(const std::string& id) const {
    if (isOver()) return "The battle has already ended.";
    if (hasPendingChoice()) return "Resolve the pending character choice first.";
    const CombatUnit& actor = activeUnit();
    const int index = actor.abilityIndex(id);
    if (index < 0 || actor.isDead()) return actor.type->name + " does not have that ability.";
    const AbilityDef& def = *actor.abilities[index];
    if (def.kind != AbilityDef::Kind::Active) return def.name + " is always in effect: there is nothing to use.";
    if (actor.cooldowns[index] > 0)
        return def.name + " is ready again in " + std::to_string(actor.cooldowns[index])
               + (actor.cooldowns[index] == 1 ? " turn." : " turns.");
    if (def.unengaged && isEngaged(actor)) return def.name + " cannot be used with an enemy next to the caster.";
    return {};
}

std::string CombatEngine::spellBlocked(const std::string& id) const {
    if (isOver()) return "Kampen er allerede slut.";
    if (hasPendingChoice()) return "Vælg først for din figur.";
    const bool side = currentTurn().isPlayer;
    for (const auto& s : (side ? m_player : m_enemy).spells) {
        if (s.def->id != id) continue;
        if (activeUnit().mad) return "Den flok er gået amok og lytter ikke i denne tur.";
        if (s.usesLeft == 0)
            return s.def->name + " er brugt i denne kamp.";
        if (const int wait = spellCooldownLeft(s); wait > 0)
            return s.def->name + " er klar igen om " + std::to_string(wait) + (wait == 1 ? " runde." : " runder.");
        return {};
    }
    return "Den trylleformular har du ikke.";
}

bool CombatEngine::castSpell(const std::string& id) {
    if (!canCastSpell(id)) return false;
    const bool side = currentTurn().isPlayer;
    CombatArmy::Spell* spell = nullptr;
    for (auto& s : (side ? m_player : m_enemy).spells) if (s.def->id == id) spell = &s;
    if (spell->usesLeft > 0) --spell->usesLeft;
    spell->readyRound = m_round + spell->def->cooldownRounds;
    const int amount = spell->def->battleDamage();
    auto& foes = side ? m_enemy.stacks : m_player.stacks;
    std::cout << "[CombatEngine] " << (side ? m_player : m_enemy).ownerName << " casts " << spell->def->name << "\n";

    CombatEvent cast;
    cast.type     = CombatEvent::Type::SpellCast;
    cast.isPlayer = side;
    cast.spellId  = id;
    const size_t castAt = m_events.size();
    m_events.push_back(cast);
    for (int i = 0; i < static_cast<int>(foes.size()); ++i) {
        if (foes[i].isDead()) continue;
        const int before = foes[i].count, hpBefore = foes[i].totalHp();
        const size_t first = m_events.size();
        // Not a blow: no bodyguard share, nobody to credit, bite or strike back.
        const bool died = hitStack(!side, i, amount, false);
        for (size_t e = first; e < m_events.size(); ++e) m_events[e].spellId = id;
        m_events[castAt].hits.push_back({!side, i, foes[i].pos, amount, before - foes[i].count, foes[i].count, died});
        // The side's total stays the hit points the other side lost (BattleStats).
        (side ? m_stats.playerDamage : m_stats.enemyDamage) += hpBefore - foes[i].totalHp();
    }
    checkWinCondition();   // the turn stays open unless that was the last of them
    return true;
}

std::vector<HexCoord> CombatEngine::shovePath(HexCoord caster, const CombatUnit& stack, int distance, bool pull) const {
    std::vector<HexCoord> out;
    if (distance <= 0 || stack.isDead() || stack.pos == caster) return out;
    // The line from the caster through the stack, carried on past it (push), or
    // the line back to the caster (pull): one hex per step, always adjacent.
    std::vector<HexCoord> line;
    if (pull) line = stack.pos.lineTo(caster);
    else {
        const HexCoord away = stack.pos - caster;
        const int reach = distance / std::max(1, away.length()) + 1;
        line = stack.pos.lineTo(stack.pos + away * reach);
    }
    const std::unordered_set<HexCoord> blocked = blockedHexes(&stack);
    for (int i = 1; i <= distance && i < static_cast<int>(line.size()); ++i) {
        if (!m_map.inBounds(line[i]) || blocked.count(line[i])) break;   // the edge, an obstacle, a stack: it stops here
        out.push_back(line[i]);
    }
    return out;
}

std::vector<HexCoord> CombatEngine::obstacleCells(const AbilityEffect& effect, HexCoord target) const {
    std::vector<HexCoord> out;
    const std::unordered_set<HexCoord> blocked = blockedHexes();
    auto take = [&](HexCoord h) {
        if (static_cast<int>(out.size()) < effect.length && m_map.inBounds(h) && !blocked.count(h)) out.push_back(h);
    };
    take(target);
    if (effect.shape != AbilityEffect::Shape::Line) return out;
    // Down the target's column: below, above, two below, two above...
    int col, row;
    CombatMap::toOffset(target, col, row);
    for (int k = 1; k < m_map.height(); ++k) {
        take(CombatMap::toHex(col, row + k));
        take(CombatMap::toHex(col, row - k));
    }
    return out;
}

std::vector<HexCoord> CombatEngine::abilityTargets(const std::string& id) const {
    std::vector<HexCoord> out;
    if (!abilityBlocked(id).empty()) return out;
    const CombatUnit& actor = activeUnit();
    const AbilityDef& def = *actor.abilities[actor.abilityIndex(id)];
    auto inRange = [&](HexCoord h) { return def.range == 0 || actor.pos.distanceTo(h) <= def.range; };
    using T = AbilityDef::Target;
    switch (def.target) {
    case T::Self:
    case T::None:
        out.push_back(actor.pos);
        break;
    case T::Enemy:
    case T::Friend: {
        const bool side = def.target == T::Friend ? actor.isPlayer : !actor.isPlayer;
        for (const auto& s : side ? m_player.stacks : m_enemy.stacks) {
            if (s.isDead() || &s == &actor || !inRange(s.pos)) continue;
            // A shove that cannot move the stack a single hex is not offered.
            bool moves = true;
            for (const auto& e : def.effects)
                if (actor.scLevel >= e.minLevel
                    && (e.type == AbilityEffect::Type::Push || e.type == AbilityEffect::Type::Pull))
                    moves = moves && !shovePath(actor.pos, s, e.distance, e.type == AbilityEffect::Type::Pull).empty();
            if (moves) out.push_back(s.pos);
        }
        break;
    }
    case T::EmptyHex: {
        const std::unordered_set<HexCoord> blocked = blockedHexes();
        for (const HexCoord& h : m_map.allHexes())
            if (inRange(h) && !blocked.count(h)) out.push_back(h);
        break;
    }
    case T::Obstacle:
        for (const auto& o : m_obstacles) if (inRange(o.cell)) out.push_back(o.cell);
        break;
    }
    return out;
}

bool CombatEngine::canUseAbility(const std::string& id, HexCoord target) const {
    const auto targets = abilityTargets(id);
    if (targets.empty()) return false;
    const AbilityDef& def = *activeUnit().abilities[activeUnit().abilityIndex(id)];
    if (def.target == AbilityDef::Target::Self || def.target == AbilityDef::Target::None) return true;
    return std::find(targets.begin(), targets.end(), target) != targets.end();
}

void CombatEngine::landStatus(bool targetIsPlayer, int index, const AbilityDef& def, const AbilityEffect& effect,
                              std::vector<const CombatUnit*>& cleared) {
    CombatUnit& unit = (targetIsPlayer ? m_player : m_enemy).stacks[index];
    if (unit.isDead()) return;
    auto& list = unit.statuses;
    // Cast again, it refreshes; two effects of one cast make one status.
    if (std::find(cleared.begin(), cleared.end(), &unit) == cleared.end()) {
        list.erase(std::remove_if(list.begin(), list.end(), [&](const CombatUnit::Status& s) { return s.id == def.id; }), list.end());
        cleared.push_back(&unit);
    }
    auto it = std::find_if(list.begin(), list.end(), [&](const CombatUnit::Status& s) { return s.id == def.id; });
    if (it == list.end()) {
        list.push_back({def.id, {}, 0, &unit == &activeUnit()});
        it = list.end() - 1;
    }
    it->mods.attack    += effect.mods.attack;
    it->mods.defense   += effect.mods.defense;
    it->mods.speed     += effect.mods.speed;
    it->mods.move      += effect.mods.move;
    it->mods.damagePct += effect.mods.damagePct;
    it->turns = std::max(it->turns, effect.rounds);
    CombatEvent ev;
    ev.type       = CombatEvent::Type::StatusApplied;
    ev.isPlayer   = targetIsPlayer;
    ev.stackIndex = index;
    ev.abilityId  = def.id;
    ev.turns      = it->turns;
    m_events.push_back(ev);
}

bool CombatEngine::useAbility(const std::string& id, HexCoord target) {
    if (!canUseAbility(id, target)) return false;
    const TurnSlot slot = currentTurn();
    CombatUnit& caster = (slot.isPlayer ? m_player : m_enemy).stacks[slot.stackIndex];
    const int abilityIndex = caster.abilityIndex(id);
    const AbilityDef& def = *caster.abilities[abilityIndex];
    using T = AbilityDef::Target;
    if (def.target == T::Self || def.target == T::None) target = caster.pos;

    // The stack the ability is aimed at, if it is aimed at one.
    bool subjectSide = slot.isPlayer;
    int subject = -1;
    if (def.target == T::Self) subject = slot.stackIndex;
    else if (def.target == T::Enemy || def.target == T::Friend) {
        subjectSide = def.target == T::Friend ? slot.isPlayer : !slot.isPlayer;
        const auto& stacks = subjectSide ? m_player.stacks : m_enemy.stacks;
        for (int i = 0; i < static_cast<int>(stacks.size()); ++i)
            if (!stacks[i].isDead() && stacks[i].pos == target) subject = i;
    }

    // Spent whether or not the roll is made; the turn's own end counts one down.
    caster.cooldowns[abilityIndex] = def.cooldown + 1;

    CombatEvent used;
    used.type           = CombatEvent::Type::AbilityUsed;
    used.isPlayer       = slot.isPlayer;
    used.stackIndex     = slot.stackIndex;
    used.targetIsPlayer = subjectSide;
    used.targetIndex    = subject;
    used.from           = caster.pos;
    used.to             = target;
    used.abilityId      = def.id;
    if (def.rollDie > 0) {
        used.curseRoll = UniformInt<int>(1, def.rollDie)(m_rng);
        used.success   = used.curseRoll >= def.rollSuccess;
    }
    const size_t usedAt = m_events.size();
    m_events.push_back(used);
    std::cout << "[CombatEngine] " << caster.type->name << " uses " << def.name
              << (used.success ? "" : " (it fails)") << "\n";

    std::vector<const CombatUnit*> cleared;
    for (const AbilityEffect& e : def.effects) {
        if (!used.success || caster.scLevel < e.minLevel) continue;
        switch (e.type) {
        case AbilityEffect::Type::Status: {
            // On the stack it is aimed at and its side around it; or (no target)
            // on one side around the caster.
            const bool side = def.target == T::None ? (e.foes ? !slot.isPlayer : slot.isPlayer) : subjectSide;
            const auto& stacks = side ? m_player.stacks : m_enemy.stacks;
            for (int i = 0; i < static_cast<int>(stacks.size()); ++i) {
                if (stacks[i].isDead()) continue;
                const bool hit = (def.target != T::None && i == subject)
                                 || (e.radius > 0 && stacks[i].pos.distanceTo(target) <= e.radius);
                if (!hit) continue;
                landStatus(side, i, def, e, cleared);
                if (e.mods.speed < 0 || e.mods.move < 0) m_events[usedAt].curseSlows = true;
            }
            break;
        }
        case AbilityEffect::Type::Push:
        case AbilityEffect::Type::Pull: {
            if (subject < 0) break;
            CombatUnit& moved = (subjectSide ? m_player : m_enemy).stacks[subject];
            const bool pull = e.type == AbilityEffect::Type::Pull;
            const auto path = shovePath(caster.pos, moved, e.distance, pull);
            if (path.empty()) break;
            CombatEvent ev;
            ev.type         = CombatEvent::Type::UnitShoved;
            ev.isPlayer     = subjectSide;
            ev.stackIndex   = subject;
            ev.abilityId    = def.id;
            ev.from         = moved.pos;
            ev.to           = path.back();
            ev.path         = path;
            ev.pull         = pull;
            // Short of the distance, unless a pull simply brought it next to the caster.
            ev.stoppedShort = static_cast<int>(path.size()) < e.distance
                              && !(pull && path.back().distanceTo(caster.pos) == 1);
            m_events.push_back(ev);
            moved.pos = path.back();
            break;
        }
        case AbilityEffect::Type::PlaceObstacle:
            for (const HexCoord& cell : obstacleCells(e, target)) {
                m_obstacles.push_back({cell, e.obstacle, e.opaque, e.hp, e.hp, false});
                CombatEvent ev;
                ev.type         = CombatEvent::Type::ObstaclePlaced;
                ev.isPlayer     = slot.isPlayer;
                ev.stackIndex   = slot.stackIndex;
                ev.abilityId    = def.id;
                ev.to           = cell;
                ev.obstacleKind = e.obstacle;
                ev.remaining    = e.hp;
                m_events.push_back(ev);
            }
            break;
        case AbilityEffect::Type::ClearObstacle: {
            auto it = std::find_if(m_obstacles.begin(), m_obstacles.end(), [&](const Obstacle& o) { return o.cell == target; });
            if (it == m_obstacles.end()) break;
            CombatEvent ev;
            ev.type         = CombatEvent::Type::ObstacleCleared;
            ev.isPlayer     = slot.isPlayer;
            ev.stackIndex   = slot.stackIndex;
            ev.abilityId    = def.id;
            ev.to           = target;
            ev.obstacleKind = it->kind;
            m_events.push_back(ev);
            m_obstacles.erase(it);
            break;
        }
        case AbilityEffect::Type::Aura:
        case AbilityEffect::Type::OpportunityStrike:
            break;   // always in effect: never part of an active ability
        }
    }
    refreshAuras();
    if (def.endsTurn) advance();
    return true;
}

bool CombatEngine::canAttack(int targetIndex) const {
    if (isOver()) return false;
    const CombatUnit& actor = activeUnit();
    const auto& enemies = actor.isPlayer ? m_enemy.stacks : m_player.stacks;
    if (targetIndex < 0 || targetIndex >= static_cast<int>(enemies.size())) return false;
    if (enemies[targetIndex].isDead()) return false;
    if (canShoot(actor)) return clearTerrainSight(actor.pos, enemies[targetIndex].pos);
    return !attackHexesFor(targetIndex).empty();
}

AttackPreview CombatEngine::previewAttack(int targetIndex) const {
    if (!canAttack(targetIndex)) return {};
    return previewAttack(targetIndex, bestAttackHex(targetIndex));
}

AttackPreview CombatEngine::previewAttack(int targetIndex, HexCoord from) const {
    if (!canAttackFrom(from, targetIndex)) return {};
    return previewAttackUnchecked(targetIndex, from);
}

AttackPreview CombatEngine::previewAttackUnchecked(int targetIndex, HexCoord from) const {
    AttackPreview p;
    if (isOver()) return p;
    CombatUnit actor = activeUnit();
    actor.pos = from;
    const auto& enemies = actor.isPlayer ? m_enemy.stacks : m_player.stacks;
    if (targetIndex < 0 || targetIndex >= static_cast<int>(enemies.size())
        || enemies[targetIndex].isDead()) return p;
    std::vector<CombatUnit> friends = actor.isPlayer ? m_player.stacks : m_enemy.stacks;
    const int self = currentTurn().stackIndex;
    friends[self].pos = from;
    {   // the auras it would stand in there
        const StatMods aura = aurasAt(actor.isPlayer, self, from);
        actor.auraBonus = aura.defense; actor.auraAttack = aura.attack;
        actor.auraSpeed = aura.speed;   actor.auraDamagePct = aura.damagePct;
    }
    const CombatUnit& target = enemies[targetIndex];

    // A companion's bodyguard takes half of a melee blow (rounded down).
    auto split = [](DamageRange& d, DamageRange& guard) {
        guard = {d.min / 2, d.max / 2, d.avg / 2};
        d = {d.min - guard.min, d.max - guard.max, d.avg - guard.avg};
    };

    p.valid  = true;
    // Engaged at `from`? (the previewed actor already stands there)
    bool engaged = false;
    for (const auto& f : enemies) engaged |= !f.isDead() && f.pos.distanceTo(from) == 1;
    p.ranged = actor.type->isRanged() && actor.shotsLeft > 0 && !engaged
               && actor.pos.distanceTo(target.pos) > 1;
    p.pinned = !p.ranged && isFlanked(target, friends);
    p.damage = p.ranged ? damageRange(actor, target, p.pinned) : meleeRange(actor, target, p.pinned);
    if (actor.type->hasAbility("lone_wolf") && fightsAlone(friends, self, from))
        p.damage = {loneWolfDamage(p.damage.min), loneWolfDamage(p.damage.max), p.damage.avg * 1.25};
    p.blocked = p.ranged && !hasLineOfSight(from, target.pos);
    if (p.blocked)
        p.damage = {std::max(1, p.damage.min / 2), std::max(1, p.damage.max / 2), std::max(1.0, p.damage.avg / 2)};
    p.guarded = !p.ranged && bodyguardFor(enemies, targetIndex) >= 0;
    if (p.guarded) split(p.damage, p.guardDamage);
    p.killsMin = killsFor(target, p.damage.min);
    p.killsMax = killsFor(target, p.damage.max);

    const bool canRetaliate = !p.ranged && !p.pinned && !target.hasRetaliated
                              && !actor.type->hasAbility("no_retaliation");
    // Retaliation only happens if the target survives; the low roll leaves the most alive.
    if (canRetaliate && p.killsMin < target.count) {
        p.retaliation = true;
        CombatUnit strongest = target;   // survivors after the low roll
        applyDamage(strongest, p.damage.min);
        CombatUnit weakest = target;     // survivors after the high roll
        applyDamage(weakest, p.damage.max);
        CombatUnit expected = target;
        applyDamage(expected, static_cast<int>(p.damage.avg));
        DamageRange hi = meleeRange(strongest, actor);
        DamageRange lo = weakest.isDead() ? DamageRange{} : meleeRange(weakest, actor);
        DamageRange mid = expected.isDead() ? DamageRange{} : meleeRange(expected, actor);
        p.retaliationDamage.min = lo.min;
        p.retaliationDamage.max = hi.max;
        p.retaliationDamage.avg = mid.avg;
        p.retaliationGuarded = bodyguardFor(friends, self) >= 0;
        if (p.retaliationGuarded) {
            DamageRange ignored;
            split(p.retaliationDamage, ignored);
        }
        p.retKillsMin = killsFor(actor, lo.min);
        p.retKillsMax = killsFor(actor, hi.max);
    }
    return p;
}

// ── SC XP ─────────────────────────────────────────────────────────────────────

void CombatEngine::awardScXp(CombatUnit& unit, const TurnSlot& slot, int amount) {
    if (!unit.isSpecialCharacter || !unit.scDef || amount <= 0) return;
    if (m_pendingChoice) return;  // pause XP while waiting for a branch choice

    unit.scXp += amount;

    CombatEvent xpEv;
    xpEv.type       = CombatEvent::Type::ScXpGained;
    xpEv.isPlayer   = slot.isPlayer;
    xpEv.stackIndex = slot.stackIndex;
    xpEv.xpAmount   = amount;
    m_events.push_back(xpEv);

    processLevelUps(unit, slot);
}

void CombatEngine::processLevelUps(CombatUnit& unit, const TurnSlot& slot) {
    while (unit.scLevel < unit.scDef->maxLevel
           && unit.scXp >= unit.scDef->xpThresholds[unit.scLevel - 1]) {
        ++unit.scLevel;

        // Always: heal on level-up (SCDef-level, branch-independent).
        unit.hpLeft = std::min(unit.hpLeft + unit.scDef->levelUpHeal,
                               unit.type->hitPoints);

        // Walk tree nodes for this level; apply auto effects or emit a choice.
        bool hasChoice = false;
        for (const auto& node : unit.scDef->tree) {
            if (node.level != unit.scLevel) continue;
            if (!nodePassesBranchGate(node, unit)) continue;

            if (!node.choices.empty()) {
                // Choice point — emit event and pause further level-up.
                CombatEvent choiceEv;
                choiceEv.type          = CombatEvent::Type::ScChoicePending;
                choiceEv.isPlayer      = slot.isPlayer;
                choiceEv.stackIndex    = slot.stackIndex;
                choiceEv.choiceLevel   = unit.scLevel;
                choiceEv.branchOptions = node.choices;
                m_events.push_back(choiceEv);

                m_pendingChoice         = true;
                m_pendingChoiceIsPlayer = slot.isPlayer;
                m_pendingChoiceStackIdx = slot.stackIndex;
                hasChoice = true;
                break;
            }

            applyNodeEffects(unit, node.autoEffects);
        }

        // Emit ScLevelUp after applying effects (or before choice UI).
        CombatEvent lvEv;
        lvEv.type       = CombatEvent::Type::ScLevelUp;
        lvEv.isPlayer   = slot.isPlayer;
        lvEv.stackIndex = slot.stackIndex;
        lvEv.newLevel   = unit.scLevel;
        m_events.push_back(lvEv);

        std::cout << "[CombatEngine] " << unit.type->name
                  << " reached level " << unit.scLevel << "!\n";

        if (hasChoice) break;  // resume after resolveScChoice()
    }
}

void CombatEngine::resolveScChoice(bool isPlayer, int stackIdx, const std::string& branchId) {
    if (!m_pendingChoice
        || isPlayer != m_pendingChoiceIsPlayer
        || stackIdx != m_pendingChoiceStackIdx) return;

    auto& stacks = isPlayer ? m_player.stacks : m_enemy.stacks;
    if (stackIdx < 0 || stackIdx >= static_cast<int>(stacks.size())) return;
    CombatUnit& unit = stacks[stackIdx];
    if (!unit.scDef) return;

    for (const auto& node : unit.scDef->tree) {
        if (node.level != unit.scLevel || node.choices.empty()) continue;
        if (!nodePassesBranchGate(node, unit)) continue;

        for (const auto& opt : node.choices) {
            if (opt.id != branchId) continue;
            unit.scChosenBranches[unit.scLevel] = branchId;
            applyNodeEffects(unit, opt.effects);
            std::cout << "[CombatEngine] " << unit.type->name
                      << " chose \"" << opt.name
                      << "\" at level " << unit.scLevel << "\n";
            break;
        }
        break;
    }

    m_pendingChoice = false;

    // Resume level-up loop in case XP crossed more than one threshold.
    TurnSlot slot { isPlayer, stackIdx };
    processLevelUps(unit, slot);
}

void CombatEngine::applyNodeEffects(CombatUnit& unit,
                                    const std::vector<NodeEffect>& effects) {
    for (const auto& ef : effects) {
        if (ef.type == "stat_mod") {
            if      (ef.key == "attack")  unit.attackBonus  += ef.value;
            else if (ef.key == "defense") unit.defenseBonus += ef.value;
            else if (ef.key == "hp")      unit.hpLeft = std::min(
                                              unit.hpLeft + ef.value, unit.type->hitPoints);
            else if (ef.key == "speed")   unit.speedBonus   += ef.value;
            else                          unit.scExtraStats[ef.key] += ef.value;
        } else if (ef.type == "unlock") {
            auto& ul = unit.scUnlocked;
            if (std::find(ul.begin(), ul.end(), ef.key) == ul.end())
                ul.push_back(ef.key);
        } else if (ef.type == "passive") {
            std::string tag = "passive:" + ef.key + ":" + std::to_string(ef.value);
            auto& ul = unit.scUnlocked;
            if (std::find(ul.begin(), ul.end(), tag) == ul.end())
                ul.push_back(tag);
        } else if (ef.type == "aura_mod") {
            unit.scExtraStats[ef.key] += ef.value;
        } else {
            std::cout << "[CombatEngine] Unknown NodeEffect type: \"" << ef.type << "\"\n";
        }
    }
}

bool CombatEngine::nodePassesBranchGate(const SCLevelNode& node,
                                         const CombatUnit& unit) const {
    if (node.requiresBranch.empty()) return true;
    for (const auto& [level, branchId] : unit.scChosenBranches)
        if (branchId == node.requiresBranch) return true;
    return false;
}

void CombatEngine::teleportUnit(bool isPlayer, int stackIdx, HexCoord pos) {
    auto& stacks = isPlayer ? m_player.stacks : m_enemy.stacks;
    if (stackIdx >= 0 && stackIdx < static_cast<int>(stacks.size()))
        stacks[stackIdx].pos = pos;
    refreshAuras();
}

// static
void CombatEngine::applyDamage(CombatUnit& target, int damage) {
    while (damage > 0 && !target.isDead()) {
        if (damage >= target.hpLeft) {
            damage -= target.hpLeft;
            target.count--;
            target.hpLeft = (target.count > 0) ? target.maxHp() : 0;
        } else {
            target.hpLeft -= damage;
            break;
        }
    }
}

bool CombatEngine::hitStack(bool targetIsPlayer, int targetIndex, int damage, bool melee,
                            const CombatUnit* striker) {
    auto& stacks = targetIsPlayer ? m_player.stacks : m_enemy.stacks;
    CombatUnit& target = stacks[targetIndex];
    auto emitDamage = [&](int index, int amount, int before, bool guard) {
        CombatEvent ev;
        ev.type       = CombatEvent::Type::UnitDamaged;
        ev.isPlayer   = targetIsPlayer;
        ev.stackIndex = index;
        ev.damage     = amount;
        ev.kills      = before - stacks[index].count;
        ev.remaining  = stacks[index].count;
        ev.bodyguard  = guard;
        m_events.push_back(ev);
        if (stacks[index].isDead()) {
            CombatEvent died;
            died.type       = CombatEvent::Type::UnitDied;
            died.isPlayer   = targetIsPlayer;
            died.stackIndex = index;
            m_events.push_back(died);
        }
    };
    // A companion's bodyguard steps into half of any melee blow.
    const int guard = melee ? bodyguardFor(stacks, targetIndex) : -1;
    int hpLost = 0, kills = 0;
    if (guard >= 0) {
        const int share = damage / 2;
        damage -= share;
        const int before = stacks[guard].count, hpBefore = stacks[guard].totalHp();
        applyDamage(stacks[guard], share);
        hpLost += hpBefore - stacks[guard].totalHp();
        kills  += before - stacks[guard].count;
        emitDamage(guard, share, before, true);
        maybeBite(striker, targetIsPlayer, guard);
    }
    const int before = target.count, hpBefore = target.totalHp();
    applyDamage(target, damage);
    hpLost += hpBefore - target.totalHp();
    kills  += before - target.count;
    recordHit(striker, targetIsPlayer, hpLost, kills);
    emitDamage(targetIndex, damage, before, false);
    maybeBite(striker, targetIsPlayer, targetIndex);
    if (guard >= 0 && stacks[guard].isDead()) refreshAuras();
    if (target.isDead()) refreshAuras();
    return target.isDead();
}

void CombatEngine::recordHit(const CombatUnit* striker, bool targetIsPlayer, int hpLost, int kills) {
    if (!striker) return;
    auto& own = targetIsPlayer ? m_enemy.stacks : m_player.stacks;   // the striker's side
    auto& rows = targetIsPlayer ? m_stats.enemy : m_stats.player;
    // Find the striker by address (equality is defined across arrays; subtracting
    // pointers into different vectors is not). Not found = a mad stack striking
    // its own side, which is not credited.
    int index = -1;
    for (int i = 0; i < static_cast<int>(own.size()); ++i)
        if (&own[i] == striker) { index = i; break; }
    if (index < 0) return;
    if (index >= static_cast<int>(rows.size())) rows.resize(own.size());
    StackStats& row = rows[index];
    row.damage += hpLost;
    row.kills  += kills;
    row.biggestHit = std::max(row.biggestHit, hpLost);
    (targetIsPlayer ? m_stats.enemyDamage : m_stats.playerDamage) += hpLost;
    if (hpLost > m_stats.maxHit.amount) m_stats.maxHit = {hpLost, !targetIsPlayer, index};
}

std::vector<BattleLoss> CombatEngine::losses(bool isPlayer) const {
    const auto& stacks = isPlayer ? m_player.stacks : m_enemy.stacks;
    const auto& rows = isPlayer ? m_stats.player : m_stats.enemy;
    std::vector<BattleLoss> out;
    for (int i = 0; i < static_cast<int>(stacks.size()) && i < static_cast<int>(rows.size()); ++i) {
        const int lost = rows[i].startCount - std::max(0, stacks[i].count);
        if (lost <= 0) continue;
        auto it = std::find_if(out.begin(), out.end(),
                               [&](const BattleLoss& l) { return l.unitId == stacks[i].type->id; });
        if (it == out.end()) out.push_back({stacks[i].type->id, lost, stacks[i].isSpecialCharacter});
        else it->count += lost;
    }
    return out;
}

bool CombatEngine::arrive(HexCoord to, const std::vector<HexCoord>& path) {
    TurnSlot& slot = m_queue[m_turn];
    CombatUnit& actor = slot.isPlayer ? m_player.stacks[slot.stackIndex]
                                      : m_enemy.stacks[slot.stackIndex];
    const HexCoord from = actor.pos;
    auto& shooters = slot.isPlayer ? m_enemy.stacks : m_player.stacks;
    // Guardians strike first, as the stack turns its back to step away.
    for (int i : opportunityStrikers(to, path)) {
        CombatUnit& g = shooters[i];
        g.hasReacted = true;
        CombatEvent blow;
        blow.type           = CombatEvent::Type::UnitAttacked;
        blow.isPlayer       = !slot.isPlayer;
        blow.stackIndex     = i;
        blow.targetIsPlayer = slot.isPlayer;
        blow.targetIndex    = slot.stackIndex;
        blow.isOpportunity  = true;
        m_events.push_back(blow);
        int damage = calcDamage(g, actor, m_rng, true);
        if (meleePenalty(g)) damage /= 2;
        if (hitStack(slot.isPlayer, slot.stackIndex, std::max(1, damage), true, &g)) return false;   // cut down mid-step
    }
    // Who may react is judged before the mover arrives (it may end up adjacent).
    std::vector<int> ready;
    for (int i = 0; i < static_cast<int>(shooters.size()); ++i) {
        const CombatUnit& s = shooters[i];
        if (!s.isDead() && hasReadiedShot(s) && canShoot(s) && !s.hasReacted
            && s.pos.distanceTo(to) < s.pos.distanceTo(from) && clearTerrainSight(s.pos, to)) ready.push_back(i);
    }
    CombatEvent ev;
    ev.type       = CombatEvent::Type::UnitMoved;
    ev.isPlayer   = slot.isPlayer;
    ev.stackIndex = slot.stackIndex;
    ev.from       = from;
    ev.to         = to;
    ev.path       = path.empty() ? walkTo(actor, to) : path;   // routed around the stacks as they stand now
    m_events.push_back(ev);
    actor.pos = to;
    m_thisTurn.moved = true;
    refreshAuras();

    for (int i : ready) {
        if (actor.isDead()) break;
        CombatUnit& s = shooters[i];
        const bool blocked = !hasLineOfSight(s.pos, to);
        --s.shotsLeft;
        s.hasReacted = true;
        CombatEvent shot;
        shot.type           = CombatEvent::Type::UnitAttacked;
        shot.isPlayer       = !slot.isPlayer;
        shot.stackIndex     = i;
        shot.targetIsPlayer = slot.isPlayer;
        shot.targetIndex    = slot.stackIndex;
        shot.blockedShot    = blocked;
        shot.isReaction     = true;
        m_events.push_back(shot);
        int damage = static_cast<int>(calcDamage(s, actor, m_rng) * kReactionFactor);
        if (blocked) damage /= 2;
        hitStack(slot.isPlayer, slot.stackIndex, std::max(1, damage), false, &s);
    }
    return !actor.isDead();
}

std::vector<int> CombatEngine::opportunityStrikers(HexCoord to, const std::vector<HexCoord>& route) const {
    std::vector<int> out;
    if (isOver()) return out;
    const CombatUnit& actor = activeUnit();
    const auto& foes = actor.isPlayer ? m_enemy.stacks : m_player.stacks;
    std::vector<HexCoord> steps{actor.pos};
    if (route.empty()) steps.push_back(to);
    else for (const HexCoord& h : route) if (h != steps.back()) steps.push_back(h);
    for (int i = 0; i < static_cast<int>(foes.size()); ++i) {
        const CombatUnit& g = foes[i];
        if (g.isDead() || !hasOpportunityStrike(g) || g.hasReacted) continue;
        for (size_t k = 1; k < steps.size(); ++k)
            if (g.pos.distanceTo(steps[k - 1]) == 1 && g.pos.distanceTo(steps[k]) > 1) { out.push_back(i); break; }
    }
    return out;
}

std::vector<CombatEngine::ReactionPreview> CombatEngine::reactionsTo(HexCoord to) const {
    std::vector<ReactionPreview> out;
    if (isOver()) return out;
    const CombatUnit& actor = activeUnit();
    const auto& shooters = actor.isPlayer ? m_enemy.stacks : m_player.stacks;
    for (int i : opportunityStrikers(to)) {
        ReactionPreview r;
        r.shooter     = i;
        r.opportunity = true;
        r.damage      = meleeRange(shooters[i], actor);
        out.push_back(r);
    }
    for (int i = 0; i < static_cast<int>(shooters.size()); ++i) {
        const CombatUnit& s = shooters[i];
        if (s.isDead() || !hasReadiedShot(s) || !canShoot(s) || s.hasReacted) continue;
        if (s.pos.distanceTo(to) >= s.pos.distanceTo(actor.pos) || !clearTerrainSight(s.pos, to)) continue;
        CombatUnit moved = actor;
        moved.pos = to;
        ReactionPreview r;
        r.shooter = i;
        r.blocked = !hasLineOfSight(s.pos, to, &actor);
        DamageRange d = damageRange(s, moved);
        const double f = kReactionFactor * (r.blocked ? 0.5 : 1.0);
        r.damage = {std::max(1, int(d.min * f)), std::max(1, int(d.max * f)), std::max(1.0, d.avg * f)};
        out.push_back(r);
    }
    return out;
}

bool CombatEngine::hasLineOfSight(HexCoord from, HexCoord to, const CombatUnit* mover) const {
    std::unordered_set<HexCoord> occupied;
    for (const auto& o : m_obstacles) if (o.opaque) occupied.insert(o.cell);
    for (const auto* army : {&m_player, &m_enemy})
        for (const auto& s : army->stacks)
            if (!s.isDead() && &s != mover) occupied.insert(s.pos);
    for (int nudge : {1, -1}) {
        const auto line = from.lineTo(to, nudge);
        bool clear = true;
        for (size_t i = 1; i + 1 < line.size() && clear; ++i)
            clear = !occupied.count(line[i]);
        if (clear) return true;
    }
    return false;
}

StatMods CombatEngine::aurasAt(bool isPlayer, int self, HexCoord pos) const {
    StatPool pool;
    for (bool side : {true, false}) {
        const auto& stacks = side ? m_player.stacks : m_enemy.stacks;
        for (int j = 0; j < static_cast<int>(stacks.size()); ++j) {
            const CombatUnit& s = stacks[j];
            if (s.isDead()) continue;
            for (const AbilityDef* ability : s.abilities) {
                if (ability->kind != AbilityDef::Kind::Aura) continue;
                for (const AbilityEffect& e : ability->effects) {
                    if (e.type != AbilityEffect::Type::Aura || s.scLevel < e.minLevel) continue;
                    const bool reaches = e.foes ? side != isPlayer : (side == isPlayer && j != self);
                    if (reaches && s.pos.distanceTo(pos) <= e.radius) pool.add(e.mods);
                }
            }
        }
    }
    return pool.total();
}

int CombatEngine::bodyguardFor(const std::vector<CombatUnit>& friends, int self) {
    if (self < 0 || self >= static_cast<int>(friends.size())) return -1;
    const CombatUnit& ward = friends[self];
    if (!ward.isSpecialCharacter || ward.isDead()) return -1;
    int best = -1, bestHp = 0;
    for (int j = 0; j < static_cast<int>(friends.size()); ++j) {
        const CombatUnit& s = friends[j];
        if (j == self || s.isDead() || s.isSpecialCharacter || s.pos.distanceTo(ward.pos) != 1) continue;
        if (s.totalHp() > bestHp) { bestHp = s.totalHp(); best = j; }
    }
    return best;
}

void CombatEngine::refreshAuras() {
    for (auto* army : {&m_player, &m_enemy})
        for (int i = 0; i < static_cast<int>(army->stacks.size()); ++i) {
            CombatUnit& unit = army->stacks[i];
            const StatMods aura = aurasAt(army == &m_player, i, unit.pos);
            unit.auraBonus = aura.defense; unit.auraAttack = aura.attack;
            unit.auraSpeed = aura.speed;   unit.auraDamagePct = aura.damagePct;
        }
}

std::vector<int> CombatEngine::threatsTo(bool isPlayer, int index) const {
    std::vector<int> out;
    const auto& own = isPlayer ? m_player.stacks : m_enemy.stacks;
    const auto& foes = isPlayer ? m_enemy.stacks : m_player.stacks;
    if (index < 0 || index >= static_cast<int>(own.size()) || own[index].isDead()) return out;
    const HexCoord at = own[index].pos;
    for (int i = 0; i < static_cast<int>(foes.size()); ++i) {
        const CombatUnit& f = foes[i];
        if (f.isDead()) continue;
        // A shooter counts only with a clear line: a blocked shot is half a threat.
        bool reaches = (canShoot(f) && hasLineOfSight(f.pos, at)) || f.pos.distanceTo(at) == 1;
        if (!reaches)
            for (const HexCoord& h : reachableFor(f))
                if (h.distanceTo(at) == 1) { reaches = true; break; }
        if (reaches) out.push_back(i);
    }
    return out;
}

void CombatEngine::doDefend() {
    TurnSlot& slot = m_queue[m_turn];
    CombatUnit& actor = slot.isPlayer ? m_player.stacks[slot.stackIndex]
                                      : m_enemy.stacks[slot.stackIndex];
    actor.isDefending = true;
    std::cout << "[CombatEngine] " << actor.type->name << " defends\n";

    CombatEvent ev;
    ev.type       = CombatEvent::Type::UnitDefended;
    ev.isPlayer   = slot.isPlayer;
    ev.stackIndex = slot.stackIndex;
    m_events.push_back(ev);

    advance();
}

void CombatEngine::doRetreat() {
    if (isOver()) return;
    std::cout << "[CombatEngine] Player retreats\n";
    m_result = CombatResult::Retreated;

    CombatEvent ev;
    ev.type   = CombatEvent::Type::BattleEnded;
    ev.result = CombatResult::Retreated;
    m_events.push_back(ev);
}

void CombatEngine::doEnemyConcede() {
    if (isOver()) return;
    std::cout << "[CombatEngine] " << m_enemy.ownerName << " concedes\n";
    m_result = CombatResult::PlayerWon;
    m_enemyConceded = true;
    CombatEvent ev;
    ev.type   = CombatEvent::Type::BattleEnded;
    ev.result = CombatResult::PlayerWon;
    m_events.push_back(ev);
}

std::vector<CombatEvent> CombatEngine::drainEvents() {
    std::vector<CombatEvent> out;
    out.swap(m_events);
    return out;
}

// ── Turn advancement ──────────────────────────────────────────────────────────

bool CombatEngine::setOpeningOrder(const std::vector<int>& playerStacks, int limit) {
    if (isOver() || battleStarted() || static_cast<int>(playerStacks.size()) > limit) return false;
    std::vector<TurnSlot> first;
    for (int i : playerStacks) {
        if (i < 0 || i >= static_cast<int>(m_player.stacks.size()) || m_player.stacks[i].isDead()) return false;
        for (const auto& f : first) if (f.stackIndex == i) return false;
        first.push_back({true, i});
    }
    std::vector<TurnSlot> rest;
    for (const auto& slot : m_queue) {
        bool chosen = false;
        for (const auto& f : first) chosen = chosen || (slot.isPlayer && slot.stackIndex == f.stackIndex);
        if (!chosen) rest.push_back(slot);
    }
    const TurnSlot before = m_queue[m_turn];
    m_queue = first;
    m_queue.insert(m_queue.end(), rest.begin(), rest.end());
    const TurnSlot& now = m_queue[0];
    if (now.isPlayer != before.isPlayer || now.stackIndex != before.stackIndex) {
        // The opening turn's experience goes to whoever actually opens.
        CombatUnit& opener = now.isPlayer ? m_player.stacks[now.stackIndex] : m_enemy.stacks[now.stackIndex];
        awardScXp(opener, m_queue[0], opener.perTurnXp);
        (before.isPlayer ? m_player : m_enemy).stacks[before.stackIndex].mad = false;   // it has not started its turn
        rollMadness(m_queue[0]);
    }
    return true;
}

void CombatEngine::advance() {
    if (isOver()) return;
    {   // the record of the turn that ends here (the winning blow's too)
        const auto& slot = currentTurn();
        m_thisTurn.serial     = m_lastTurn.serial + 1;
        m_thisTurn.isPlayer   = slot.isPlayer;
        m_thisTurn.stackIndex = slot.stackIndex;
        m_thisTurn.mad        = (slot.isPlayer ? m_player : m_enemy).stacks[slot.stackIndex].mad;
        m_lastTurn = std::move(m_thisTurn);
        m_thisTurn = TurnRecord{};
    }

    checkWinCondition();
    if (isOver()) return;

    const auto completed = currentTurn();
    auto& actor = (completed.isPlayer ? m_player : m_enemy).stacks[completed.stackIndex];
    // Its statuses count one turn down (one cast on this very turn does not);
    // so do its abilities' cooldowns.
    for (auto& status : actor.statuses) {
        if (status.fresh) status.fresh = false;
        else --status.turns;
    }
    actor.statuses.erase(std::remove_if(actor.statuses.begin(), actor.statuses.end(),
                                        [](const CombatUnit::Status& st) { return st.turns <= 0; }), actor.statuses.end());
    for (int& left : actor.cooldowns) if (left > 0) --left;
    actor.mad = false;   // madness lasts one turn
    ++m_turn;

    // Skip any stacks that died mid-round (retaliation, splash, etc.)
    while (m_turn < static_cast<int>(m_queue.size())) {
        const TurnSlot& s = m_queue[m_turn];
        const CombatUnit& u = s.isPlayer ? m_player.stacks[s.stackIndex]
                                         : m_enemy.stacks[s.stackIndex];
        if (!u.isDead()) break;
        ++m_turn;
    }

    if (m_turn >= static_cast<int>(m_queue.size())) {
        // All living stacks have acted — start next round
        ++m_round;
        m_turn = 0;

        for (auto& s : m_player.stacks) { s.hasRetaliated = false; s.hasReacted = false; }
        for (auto& s : m_enemy.stacks)  { s.hasRetaliated = false; s.hasReacted = false; }

        buildQueue();
        std::cout << "[CombatEngine] --- Round " << m_round << " ---\n";
    }

    // Per-turn XP for the newly active SC (fires each time a unit becomes active,
    // including the first turn of each round after queue rebuild).
    if (!isOver()) {
        TurnSlot& newSlot = m_queue[m_turn];
        CombatUnit& newActive = newSlot.isPlayer ? m_player.stacks[newSlot.stackIndex]
                                                 : m_enemy.stacks[newSlot.stackIndex];
        newActive.isDefending = false;   // a defensive stance lasts until the stack's next turn (HoMM3)
        awardScXp(newActive, newSlot, newActive.perTurnXp);
        rollMadness(newSlot);
    }
}

// ── Private ───────────────────────────────────────────────────────────────────

void CombatEngine::placeArmies() {
    // Companions take the zone's first hexes (on the field: the back line,
    // centre outwards).  Troops then wall them in — the free zone hexes around
    // a companion, front ones (nearest the other side's zone) first — and fill
    // the rest of the zone in its order.
    // The enemy side looks around its companions in the image of the player's
    // direction order (FieldSymmetry), so two like armies on a symmetric layout
    // stand as each other's images.
    const int width = m_map.width();
    auto place = [width](CombatArmy& army, const std::vector<HexCoord>& spawns, const std::vector<HexCoord>& foeZone, bool imaged) {
        auto front = [&](HexCoord h) {
            int d = INT_MAX;
            for (const HexCoord& f : foeZone) d = std::min(d, h.distanceTo(f));
            return d;
        };
        std::vector<HexCoord> taken;
        size_t next = 0;
        for (auto& s : army.stacks)
            if (s.isSpecialCharacter && next < spawns.size()) taken.push_back(s.pos = spawns[next++]);
        std::vector<HexCoord> order;
        auto add = [&](HexCoord h) {
            if (std::find(spawns.begin(), spawns.end(), h) == spawns.end()) return;   // not a deployment hex
            if (std::find(taken.begin(), taken.end(), h) != taken.end()) return;
            if (std::find(order.begin(), order.end(), h) != order.end()) return;
            order.push_back(h);
        };
        std::vector<HexCoord> around;
        for (const HexCoord& c : taken)
            for (int dir = 0; dir < 6; ++dir) around.push_back(c.neighbor(imaged ? FieldSymmetry::imageDir(width, dir) : dir));
        std::stable_sort(around.begin(), around.end(), [&](HexCoord a, HexCoord b) {
            return front(a) < front(b);   // front first
        });
        for (const HexCoord& h : around) add(h);
        for (const HexCoord& h : spawns) add(h);
        size_t k = 0;
        for (auto& s : army.stacks)
            if (!s.isSpecialCharacter && k < order.size()) s.pos = order[k++];
    };
    place(m_player, m_playerZone, m_enemyZone, false);
    place(m_enemy, m_enemyZone, m_playerZone, true);
}

void CombatEngine::buildQueue() {
    m_queue.clear();

    for (int i = 0; i < static_cast<int>(m_player.stacks.size()); ++i)
        if (!m_player.stacks[i].isDead())
            m_queue.push_back({ true, i });

    for (int i = 0; i < static_cast<int>(m_enemy.stacks.size()); ++i)
        if (!m_enemy.stacks[i].isDead())
            m_queue.push_back({ false, i });

    // Higher speed + battle roll acts first; ties between the sides go by the
    // round's coin (tiesGoToPlayer), ties within a side by army order.
    const bool playerTies = tiesGoToPlayer(m_round);
    std::stable_sort(m_queue.begin(), m_queue.end(),
        [&](const TurnSlot& a, const TurnSlot& b) {
            const CombatUnit& ua = a.isPlayer ? m_player.stacks[a.stackIndex]
                                              : m_enemy.stacks[a.stackIndex];
            const CombatUnit& ub = b.isPlayer ? m_player.stacks[b.stackIndex]
                                              : m_enemy.stacks[b.stackIndex];
            // An ambush (or a surprise of our own): one whole side opens round one.
            if (m_round == 1 && a.isPlayer != b.isPlayer && m_firstMove != CombatLayout::FirstMove::Normal)
                return a.isPlayer == (m_firstMove == CombatLayout::FirstMove::PlayerFirst);
            int sa = ua.initiativeScore();
            int sb = ub.initiativeScore();
            if (sa != sb) return sa > sb;
            return a.isPlayer != b.isPlayer && a.isPlayer == playerTies;
        });
}

void CombatEngine::checkWinCondition() {
    if (m_enemy.allDead()) {
        m_result = CombatResult::PlayerWon;
        std::cout << "[CombatEngine] " << m_player.ownerName << " wins!\n";
        CombatEvent ev;
        ev.type   = CombatEvent::Type::BattleEnded;
        ev.result = CombatResult::PlayerWon;
        m_events.push_back(ev);
    } else if (m_player.allDead()) {
        m_result = CombatResult::EnemyWon;
        std::cout << "[CombatEngine] " << m_enemy.ownerName << " wins!\n";
        CombatEvent ev;
        ev.type   = CombatEvent::Type::BattleEnded;
        ev.result = CombatResult::EnemyWon;
        m_events.push_back(ev);
    }
}
