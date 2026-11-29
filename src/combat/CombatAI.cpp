#include "CombatAI.h"
#include "CombatEngine.h"
#include "CombatUnit.h"
#include "core/Random.h"
#include <algorithm>
#include <array>
#include <climits>
#include <cmath>
#include <queue>
#include <unordered_map>
#include <unordered_set>

// ── Tuning ────────────────────────────────────────────────────────────────────
namespace {
constexpr double kWipeBonus        = 0.35;  // × target threat, for destroying a stack outright
constexpr double kShooterThreat    = 1.25;  // shooters are worth more: they hit anything, anywhere
constexpr double kNextTurn         = 0.90;  // value of an attack one turn from now
constexpr double kPerExtraTurn     = 0.75;  // further decay per extra turn of walking
constexpr double kSecondTarget     = 0.25;  // hexes threatening two stacks are better
constexpr double kClaimPenalty     = 0.35;  // per ally already heading for the same target
constexpr double kCrowdPenalty     = 0.03;  // × own threat, per ally next to the destination
constexpr double kApproach         = 0.01;  // × own threat, per hex from the nearest enemy
constexpr double kDangerWeight     = 0.40;  // exposure to strikes, fades out by round 4
constexpr double kDefendShield     = 0.10;  // defending takes roughly 10% less damage
constexpr double kPoolFraction     = 0.08;  // candidates within 8% of the best are eligible
constexpr double kTemperature      = 0.025; // softmax temperature (fraction of score scale)
constexpr double kVolleyTieBreak   = 0.2;   // × threat lost to an avoidable volley: prefer, never refuse
constexpr double kLethalVolley     = 0.5;   // a volley leaving less than this much of the stack is avoided
constexpr double kCompanionValue   = 1.25;  // companions: their aura and their loss count beyond their damage
// Abilities, in threat (damage per turn) like everything else.
constexpr double kAttackPoint      = 0.05;  // a point of attack: +5% damage (the damage formula)
constexpr double kDefensePoint     = 0.03;  // a point of defence: about 3% of the stack kept alive
constexpr double kSpeedPoint       = 0.02;  // acting sooner / walking further: a small edge
constexpr double kStatusDecay      = 0.8;   // each further turn of a status counts a little less
constexpr double kFreed            = 0.5;   // × its threat: a shooter or character no longer engaged
constexpr double kFreedPartly      = 0.15;  // …while another enemy still stands next to it
constexpr double kOutOfReach       = 0.3;   // × its threat: a melee stack that can strike nothing this turn
constexpr double kLaneShut         = 0.4;   // × its threat: a melee stack walled off from our shooters and characters

constexpr int kFar   = INT_MAX / 4;

// Everything the scorer needs about the current actor, computed once per turn.
struct Ctx {
    const CombatEngine& eng;
    const CombatUnit&   actor;
    bool                side;          // actor.isPlayer
    const std::vector<CombatUnit>& own;
    const std::vector<CombatUnit>& foes;
    int                 actorIdx;
    std::vector<double> foeThreat;     // damage/turn each foe deals to our side
    std::vector<double> allyThreat;    // damage/turn each of our stacks deals to theirs
    double              ownThreat = 0; // damage/turn the actor deals to the foes
    std::vector<bool>   foeActed;      // foe already acted this round
    std::vector<int>    claims;        // allies heading for each foe
    std::vector<std::vector<int>> reach;  // per foe, per hex (CombatMap::index): walking distance to an attack hex
    std::vector<bool>   blocked;           // obstacles and living stacks except the actor
    double              dangerWeight = 0;
    double              volleyFloor = 0;             // cheapest volley (threat lost) of any hex that closes in
    double              volleyFloorDamage = 0;       // …and its damage
    double              patience = 1;            // weight of plans vs acting now
    bool                shooter = false;         // actor can shoot this turn

    explicit Ctx(const CombatEngine& e)
        : eng(e), actor(e.activeUnit()), side(actor.isPlayer),
          own(side ? e.playerArmy().stacks : e.enemyArmy().stacks),
          foes(side ? e.enemyArmy().stacks : e.playerArmy().stacks),
          actorIdx(e.currentTurn().stackIndex) {}
    int cellIndex(HexCoord h) const { return eng.map().index(h); }
};

double threatOf(const CombatUnit& u, const std::vector<CombatUnit>& victims) {
    double sum = 0; int n = 0;
    for (const auto& v : victims) {
        if (v.isDead()) continue;
        sum += CombatEngine::damageRange(u, v).avg;
        ++n;
    }
    double t = n ? sum / n : 0.0;
    if (u.type->isRanged() && u.shotsLeft > 0) t *= kShooterThreat;
    return t;
}

// Threat removed by dealing `dmg` to foe i (+ chance of wiping the stack).
double killValue(const Ctx& c, int i, const DamageRange& dmg) {
    const CombatUnit& e = c.foes[i];
    const double hp = std::max(1, e.totalHp());
    double v = c.foeThreat[i] * std::min(dmg.avg, hp) / hp;
    double wipe = 0;
    if (dmg.min >= hp)      wipe = 1;
    else if (dmg.max >= hp) wipe = double(dmg.max - hp) / std::max(1, dmg.max - dmg.min);
    return v + kWipeBonus * c.foeThreat[i] * wipe;
}

// Threat the actor loses by taking `dmg`.
double lossValue(const Ctx& c, double dmg) {
    const double hp = std::max(1, c.actor.totalHp());
    return c.ownThreat * std::min(dmg, hp) / hp;
}

// `stack` after losing `dmg` HP (approximate: whole creatures only).
CombatUnit afterDamage(const CombatUnit& stack, double dmg) {
    CombatUnit copy = stack;
    copy.count -= CombatEngine::killsFor(stack, static_cast<int>(dmg));
    return copy;
}

bool allyAt(const Ctx& c, HexCoord h) {
    for (int i = 0; i < (int)c.own.size(); ++i)
        if (i != c.actorIdx && !c.own[i].isDead() && c.own[i].pos == h) return true;
    return false;
}

// Would foe i be pinned if the actor struck it from `from`?
bool pinnedFrom(const Ctx& c, int i, HexCoord from) {
    const HexCoord p = c.foes[i].pos;
    for (int dir = 0; dir < 3; ++dir) {
        HexCoord a = p.neighbor(dir), b = p.neighbor(dir + 3);
        bool hasA = a == from || allyAt(c, a);
        bool hasB = b == from || allyAt(c, b);
        if (hasA && hasB) return true;
    }
    return false;
}

// Does foe i strike before the actor's next turn?
bool strikesFirst(const Ctx& c, int i) {
    if (!c.foeActed[i]) return true;
    // Next round's order, as the engine will build it (CombatEngine::buildQueue).
    const int fs = c.foes[i].initiativeScore(), as = c.actor.initiativeScore();
    return fs > as || (fs == as && c.eng.tiesGoToPlayer(c.eng.roundNumber() + 1) == c.foes[i].isPlayer);
}

// Can foe e strike a stack standing on h before that stack acts again?
// Move-and-attack: any melee foe within its move range + 1 (ignoring blockers).
bool canReach(const CombatUnit& e, HexCoord h) {
    return e.pos.distanceTo(h) - 1 <= e.effectiveMove();
}

// Net expected loss of ending our turn on h: strikes from melee foes that act
// before our next turn and can reach h (move + attack), each splitting its
// attention between all of our stacks it can reach, minus the value of our
// retaliation.  Foe `ignore` (a stack we expect to destroy) is skipped.
double exposureAt(const Ctx& c, HexCoord h, bool defending, int ignore = -1) {
    double danger = 0;
    CombatUnit me = c.actor;
    me.pos = h;
    me.isDefending = defending;
    for (int i = 0; i < (int)c.foes.size(); ++i) {
        const CombatUnit& e = c.foes[i];
        if (i == ignore || e.isDead() || !strikesFirst(c, i) || !canReach(e, h)) continue;
        // A shooter hurts us wherever we stand (adjacency only swaps its shot
        // for a strike we can answer), so it is never a reason to hold back.
        if (e.type->isRanged() && e.shotsLeft > 0) continue;
        int targets = 1;
        for (int j = 0; j < (int)c.own.size(); ++j)
            if (j != c.actorIdx && !c.own[j].isDead() && canReach(e, c.own[j].pos)) ++targets;
        const double share = 1.0 / targets;
        const double incoming = CombatEngine::meleeRange(e, me).avg;
        danger += share * lossValue(c, incoming);
        // Retaliation, unless it is already spent for the round the strike lands in.
        const bool spent = c.actor.hasRetaliated && !c.foeActed[i];
        if (!spent && !e.type->hasAbility("no_retaliation")) {
            CombatUnit hurt = afterDamage(me, incoming);
            if (!hurt.isDead())
                danger -= 0.8 * share * killValue(c, i, CombatEngine::meleeRange(hurt, e));
        }
    }
    return danger;
}

// Threat lost to enemy shooters firing as we walk to h (reaction fire).
double reactionLoss(const Ctx& c, HexCoord h) {
    if (h == c.actor.pos) return 0;
    double loss = 0;
    for (const auto& r : c.eng.reactionsTo(h)) loss += lossValue(c, r.damage.avg);
    // Avoiding a volley only postpones it (the next approach draws it too), so
    // it is a tie-breaker between otherwise equal moves, not a reason to wait.
    return kVolleyTieBreak * std::max(0.0, loss - c.volleyFloor);
}

// Fraction of the actor left standing after the volley a walk to h draws,
// beyond the cheapest way of closing in (that much is lost to the archers
// whatever we do — waiting or sidestepping only lets them shoot on their turn).
double survivesVolley(const Ctx& c, HexCoord h) {
    if (h == c.actor.pos) return 1;
    double dmg = 0;
    for (const auto& r : c.eng.reactionsTo(h)) dmg += r.damage.avg;
    dmg = std::max(0.0, dmg - c.volleyFloorDamage);
    const double left = std::clamp(1.0 - dmg / std::max(1, c.actor.totalHp()), 0.0, 1.0);
    return left < kLethalVolley ? left : 1.0;   // only a crippling volley changes the plan
}

// Value of attacking foe i next turn from hex h (melee), or of shooting it.
double futureAttackValue(const Ctx& c, int i, HexCoord h, bool shot) {
    const CombatUnit& e = c.foes[i];
    CombatUnit me = c.actor;
    me.pos = h;
    const bool pinned = !shot && pinnedFrom(c, i, h);
    DamageRange dmg = shot ? CombatEngine::damageRange(me, e, pinned) : CombatEngine::meleeRange(me, e, pinned);
    if (shot && !c.eng.hasLineOfSight(h, e.pos, &c.actor)) {   // a blocked shot loses half
        dmg.min /= 2; dmg.max /= 2; dmg.avg /= 2;
    }
    double v = killValue(c, i, dmg);
    if (!shot && !pinned && !me.type->hasAbility("no_retaliation")) {
        CombatUnit hurt = afterDamage(e, dmg.avg);
        if (!hurt.isDead()) v -= lossValue(c, CombatEngine::meleeRange(hurt, me).avg);
    }
    // Moving toward something is never worthless, even into a bad trade.
    return std::max(v, 0.15 * killValue(c, i, dmg));
}

// Best discounted attack the actor sets up by ending its turn on h.
double positionValue(const Ctx& c, HexCoord h) {
    const int idx = c.cellIndex(h);
    const int range = std::max(1, c.actor.effectiveMove());
    double best = 0, second = 0;
    for (int i = 0; i < (int)c.foes.size(); ++i) {
        const CombatUnit& e = c.foes[i];
        if (e.isDead()) continue;
        double v;
        if (c.shooter) {
            // A melee foe that can close in before our next turn turns the shot
            // into a melee strike — so stepping away from it (kiting) gains
            // nothing, and the scorer never plays keep-away.
            const bool chaser = !(e.type->isRanged() && e.shotsLeft > 0) && strikesFirst(c, i)
                                && e.pos.distanceTo(h) - 1 <= e.effectiveMove();
            const bool shot = e.pos.distanceTo(h) > 1 && !chaser;
            v = futureAttackValue(c, i, h, shot) * kNextTurn;
        } else {
            const int d = idx >= 0 ? c.reach[i][idx] : kFar;
            if (d >= kFar) continue;
            // Move-and-attack: anything within one move is struck next turn.
            const int turns = d <= range ? 0 : (d - range + range - 1) / range;
            v = futureAttackValue(c, i, h, false) * kNextTurn * std::pow(kPerExtraTurn, turns);
            v /= 1.0 + kClaimPenalty * c.claims[i];
        }
        if (v > best) { second = best; best = v; }
        else if (v > second) second = v;
    }
    double value = best + kSecondTarget * second;

    int nearest = kFar, crowd = 0;
    for (const auto& e : c.foes)
        if (!e.isDead()) nearest = std::min(nearest, e.pos.distanceTo(h));
    for (int j = 0; j < (int)c.own.size(); ++j)
        if (j != c.actorIdx && !c.own[j].isDead() && c.own[j].pos.distanceTo(h) == 1) ++crowd;
    if (!c.shooter && nearest < kFar) value -= kApproach * c.ownThreat * nearest;
    value -= kCrowdPenalty * c.ownThreat * crowd;
    return value;
}

// Multi-source BFS from the free hexes around foe i.
void buildReach(Ctx& c, int i) {
    auto& dist = c.reach[i];
    dist.assign(c.eng.map().cellCount(), kFar);
    std::queue<HexCoord> frontier;
    const HexCoord p = c.foes[i].pos;
    for (int dir = 0; dir < 6; ++dir) {
        HexCoord n = p.neighbor(dir);
        int k = c.cellIndex(n);
        if (k < 0 || c.blocked[k] || dist[k] == 0) continue;
        dist[k] = 0;
        frontier.push(n);
    }
    while (!frontier.empty()) {
        HexCoord h = frontier.front(); frontier.pop();
        const int d = dist[c.cellIndex(h)];
        for (int dir = 0; dir < 6; ++dir) {
            HexCoord n = h.neighbor(dir);
            int k = c.cellIndex(n);
            if (k < 0 || c.blocked[k] || dist[k] <= d + 1) continue;
            dist[k] = d + 1;
            frontier.push(n);
        }
    }
}

void prepare(Ctx& c) {
    const auto& order = c.eng.turnOrder();
    c.foeActed.assign(c.foes.size(), false);
    for (int k = 0; k < c.eng.turnIndex() && k < (int)order.size(); ++k)
        if (order[k].isPlayer != c.side) c.foeActed[order[k].stackIndex] = true;

    c.foeThreat.resize(c.foes.size());
    for (int i = 0; i < (int)c.foes.size(); ++i)
        c.foeThreat[i] = c.foes[i].isDead() ? 0 : threatOf(c.foes[i], c.own);
    c.ownThreat = threatOf(c.actor, c.foes);
    c.allyThreat.resize(c.own.size());
    for (int j = 0; j < (int)c.own.size(); ++j)
        c.allyThreat[j] = c.own[j].isDead() ? 0 : threatOf(c.own[j], c.foes) * (c.own[j].isSpecialCharacter ? kCompanionValue : 1.0);
    // Hunt the other side's companions; keep our own out of harm's way.
    for (int i = 0; i < (int)c.foes.size(); ++i)
        if (c.foes[i].isSpecialCharacter) c.foeThreat[i] *= kCompanionValue;
    if (c.actor.isSpecialCharacter) c.ownThreat *= kCompanionValue;
    c.shooter = c.eng.canShoot(c.actor);   // an engaged shooter fights like melee

    // Claims: which foe is each ally (melee) currently going for?
    c.claims.assign(c.foes.size(), 0);
    for (int j = 0; j < (int)c.own.size(); ++j) {
        const CombatUnit& a = c.own[j];
        if (j == c.actorIdx || a.isDead() || (a.type->isRanged() && a.shotsLeft > 0)) continue;
        int best = -1, bestDist = kFar;
        for (int i = 0; i < (int)c.foes.size(); ++i) {
            if (c.foes[i].isDead()) continue;
            int d = a.pos.distanceTo(c.foes[i].pos);
            if (d < bestDist) { bestDist = d; best = i; }
        }
        if (best >= 0) ++c.claims[best];
    }

    c.blocked.assign(c.eng.map().cellCount(), false);
    for (const auto& o : c.eng.obstacles()) {
        const int k = c.cellIndex(o.cell);
        if (k >= 0) c.blocked[k] = true;
    }
    auto mark = [&](const std::vector<CombatUnit>& stacks, bool isOwn) {
        for (int j = 0; j < (int)stacks.size(); ++j) {
            if (stacks[j].isDead() || (isOwn && j == c.actorIdx)) continue;
            int k = c.cellIndex(stacks[j].pos);
            if (k >= 0) c.blocked[k] = true;
        }
    };
    mark(c.own, true);
    mark(c.foes, false);
    c.reach.resize(c.foes.size());
    for (int i = 0; i < (int)c.foes.size(); ++i)
        if (!c.foes[i].isDead()) buildReach(c, i);

    // Plans lose value as the battle drags on: late rounds favour striking now.
    c.patience = std::max(0.4, 1.0 - 0.05 * (c.eng.roundNumber() - 1));

    // Caution fades each round so cautious AIs cannot stall a battle forever.
    c.dangerWeight = kDangerWeight * std::max(0.0, 1.0 - 0.34 * (c.eng.roundNumber() - 1));
    bool foeShoots = false, weShoot = false;
    for (const auto& e : c.foes) foeShoots |= !e.isDead() && e.type->isRanged() && e.shotsLeft > 0;
    for (const auto& a : c.own)  weShoot   |= !a.isDead() && a.type->isRanged() && a.shotsLeft > 0;
    if (foeShoots && !weShoot) c.dangerWeight = 0;   // waiting only feeds their archers
    // Reaction fire: holding back does not escape the enemy's archers (they
    // shoot on their own turn anyway), so a walk is charged only for the volley
    // it draws beyond the cheapest way of closing in — the AI picks *how* to
    // approach, never *whether* to.
    double floor = -1;
    for (const HexCoord& h : c.eng.reachableTiles()) {
        bool closes = false;   // closer to at least one living foe
        for (const auto& e : c.foes)
            closes |= !e.isDead() && e.pos.distanceTo(h) < e.pos.distanceTo(c.actor.pos);
        if (!closes) continue;
        double loss = 0, dmg = 0;
        for (const auto& r : c.eng.reactionsTo(h)) { loss += lossValue(c, r.damage.avg); dmg += r.damage.avg; }
        if (floor < 0 || loss < floor) { floor = loss; c.volleyFloorDamage = dmg; }
    }
    c.volleyFloor = std::max(0.0, floor);
}

// ── Abilities: what an effect is worth ────────────────────────────────────────

// What `mods` add to (or take from) a stack dealing `threat` per turn, per turn.
double modsValue(const StatMods& m, double threat) {
    return threat * (m.damagePct / 100.0 + kAttackPoint * m.attack + kDefensePoint * m.defense
                     + kSpeedPoint * (m.speed + m.move));
}

// A status of `rounds` turns: each further turn counts a little less.
double overTurns(int rounds) {
    double sum = 0, weight = 1;
    for (int k = 0; k < rounds && k < 6; ++k) { sum += weight; weight *= kStatusDecay; }
    return sum;
}

// Our stacks an enemy next to them hurts most: shooters with ammo and characters.
bool worthShielding(const CombatUnit& u) {
    return !u.isDead() && (u.isSpecialCharacter || (u.type->isRanged() && u.shotsLeft > 0));
}

// What the actor's auras are worth with it standing on h.
double auraValueAt(const Ctx& c, HexCoord h) {
    double v = 0;
    for (const AbilityDef* a : c.actor.abilities) {
        if (a->kind != AbilityDef::Kind::Aura) continue;
        for (const AbilityEffect& e : a->effects) {
            if (e.type != AbilityEffect::Type::Aura || c.actor.scLevel < e.minLevel) continue;
            if (e.foes) {
                for (int i = 0; i < (int)c.foes.size(); ++i)
                    if (!c.foes[i].isDead() && c.foes[i].pos.distanceTo(h) <= e.radius) v -= modsValue(e.mods, c.foeThreat[i]);
            } else {
                for (int j = 0; j < (int)c.own.size(); ++j)
                    if (j != c.actorIdx && !c.own[j].isDead() && c.own[j].pos.distanceTo(h) <= e.radius)
                        v += modsValue(e.mods, c.allyThreat[j]);
            }
        }
    }
    return v;
}

// A status effect of `def` aimed at `target` (the engine's rule for who it lands on).
double statusValue(const Ctx& c, const AbilityDef& def, const AbilityEffect& e, HexCoord target) {
    using T = AbilityDef::Target;
    const bool onFoes = def.target == T::Enemy || (def.target == T::None && e.foes);
    const auto& stacks = onFoes ? c.foes : c.own;
    double v = 0;
    for (int i = 0; i < (int)stacks.size(); ++i) {
        const CombatUnit& u = stacks[i];
        if (u.isDead() || u.hasStatus(def.id)) continue;   // already under it: nothing gained
        const bool hit = (def.target != T::None && u.pos == target) || (e.radius > 0 && u.pos.distanceTo(target) <= e.radius);
        if (!hit) continue;
        const double perTurn = modsValue(e.mods, onFoes ? c.foeThreat[i] : c.allyThreat[i]);
        v += (onFoes ? -perTurn : perTurn) * overTurns(e.rounds);
    }
    return v;
}

// Our stack j carried from where it stands to `to`: a shooter or character
// taken out of an enemy's reach (or put into it), a melee stack brought within
// a walk of an enemy (or taken out of the fight).
double friendShoveValue(const Ctx& c, int j, HexCoord to) {
    const CombatUnit& a = c.own[j];
    const HexCoord from = a.pos;
    auto engaged = [&](HexCoord at) {
        for (const auto& e : c.foes) if (!e.isDead() && e.pos.distanceTo(at) == 1) return true;
        return false;
    };
    double v = 0;
    const bool was = engaged(from), now = engaged(to);
    if (worthShielding(a)) {
        if (was && !now) v += kFreed * c.allyThreat[j];
        if (!was && now) v -= kFreed * c.allyThreat[j];
    }
    if (!(a.type->isRanged() && a.shotsLeft > 0)) {
        CombatUnit moved = a;
        moved.pos = to;
        int before = 0, after = 0;
        for (const auto& e : c.foes) {
            if (e.isDead()) continue;
            before += canReach(a, e.pos);
            after  += canReach(moved, e.pos);
        }
        if (before == 0 && after > 0) v += kOutOfReach * c.allyThreat[j];
        if (before > 0 && after == 0) v -= kOutOfReach * c.allyThreat[j];
    }
    return v;
}

// Foe i carried from where it stands to `to`.
double shoveValue(const Ctx& c, int i, HexCoord to) {
    const CombatUnit& e = c.foes[i];
    const HexCoord from = e.pos;
    double v = 0;
    for (int j = 0; j < (int)c.own.size(); ++j) {
        if (!worthShielding(c.own[j])) continue;
        const bool was = c.own[j].pos.distanceTo(from) == 1, now = c.own[j].pos.distanceTo(to) == 1;
        if (was && !now) {
            bool held = false;   // by another enemy
            for (int k = 0; k < (int)c.foes.size(); ++k)
                held |= k != i && !c.foes[k].isDead() && c.foes[k].pos.distanceTo(c.own[j].pos) == 1;
            v += (held ? kFreedPartly : kFreed) * c.allyThreat[j];
        } else if (!was && now) v -= kFreed * c.allyThreat[j];
    }
    auto engaged = [&](HexCoord at) {
        for (const auto& a : c.own) if (!a.isDead() && a.pos.distanceTo(at) == 1) return true;
        return false;
    };
    if (e.type->isRanged() && e.shotsLeft > 0) {
        // A shooter in our reach cannot shoot; one shoved clear can again.
        const bool was = engaged(from), now = engaged(to);
        if (!was && now) v += kFreed * c.foeThreat[i];
        if (was && !now) v -= kFreed * c.foeThreat[i];
    } else {
        CombatUnit moved = e;
        moved.pos = to;
        int before = 0, after = 0;
        for (const auto& a : c.own) {
            if (a.isDead()) continue;
            before += canReach(e, a.pos);
            after  += canReach(moved, a.pos);
        }
        if (before > 0 && after == 0) v += kOutOfReach * c.foeThreat[i];
        if (before == 0 && after > 0) v -= kOutOfReach * c.foeThreat[i];
    }
    return v;
}

// Can `u` walk, this turn, next to a living stack of `targets` that `wanted`
// accepts, with `walls` in the way too? (Standing next to one already counts.)
// `open` (if given): an obstacle's hex counted as cleared.
template <typename Wanted>
bool walksNextTo(const Ctx& c, const CombatUnit& u, const std::vector<CombatUnit>& targets, Wanted wanted,
                 const std::vector<HexCoord>& walls, const HexCoord* open = nullptr) {
    auto next = [&](HexCoord h) {
        for (const auto& t : targets) if (!t.isDead() && wanted(t) && t.pos.distanceTo(h) == 1) return true;
        return false;
    };
    if (next(u.pos)) return true;
    std::vector<int> steps(c.eng.map().cellCount(), -1);
    std::queue<HexCoord> frontier;
    steps[c.cellIndex(u.pos)] = 0;
    frontier.push(u.pos);
    while (!frontier.empty()) {
        const HexCoord h = frontier.front(); frontier.pop();
        const int d = steps[c.cellIndex(h)];
        if (d >= u.effectiveMove()) continue;
        for (int dir = 0; dir < 6; ++dir) {
            const HexCoord n = h.neighbor(dir);
            const int k = c.cellIndex(n);
            if (k < 0 || steps[k] >= 0 || (c.blocked[k] && !(open && n == *open)) || n == c.actor.pos
                || std::find(walls.begin(), walls.end(), n) != walls.end()) continue;
            if (next(n)) return true;
            steps[k] = d + 1;
            frontier.push(n);
        }
    }
    return false;
}

// Would obstacles on `cells` stand in a line of sight that is clear now?
bool cutsSight(HexCoord from, HexCoord to, const std::vector<HexCoord>& cells) {
    for (int nudge : {1, -1}) {
        const auto line = from.lineTo(to, nudge);
        bool clear = true;
        for (size_t i = 1; i + 1 < line.size() && clear; ++i)
            clear = std::find(cells.begin(), cells.end(), line[i]) == cells.end();
        if (clear) return false;
    }
    return true;
}

// Would a line of sight that an opaque obstacle on `cell` blocks now be clear without it?
bool opensSight(const Ctx& c, HexCoord from, HexCoord to, HexCoord cell) {
    if (c.eng.clearTerrainSight(from, to)) return false;
    for (int nudge : {1, -1}) {
        const auto line = from.lineTo(to, nudge);
        bool clear = true;
        for (size_t i = 1; i + 1 < line.size() && clear; ++i) {
            const auto* o = c.eng.obstacleAt(line[i]);
            clear = !(o && o->opaque) || line[i] == cell;
        }
        if (clear) return true;
    }
    return false;
}

bool shootsNow(const CombatUnit& u) { return !u.isDead() && u.type->isRanged() && u.shotsLeft > 0; }

// Obstacles on `cells`. Two things make them worth building:
//  - the enemy melee stacks they shut out of reaching our shooters and characters
//    this turn. A wall buys time, and time is worth having only to the side that
//    shoots more: to the other this part is worth nothing;
//  - (opaque ones) an enemy shooter left with nobody to shoot at: it sees none
//    of our stacks past the obstacle.
// Less what they cost us: our own melee shut out of every enemy, and (opaque
// ones) the shots they take from our shooters.
double wallValue(const Ctx& c, const AbilityEffect& effect, const std::vector<HexCoord>& cells) {
    double ours = 0, theirs = 0;
    for (int j = 0; j < (int)c.own.size(); ++j) if (shootsNow(c.own[j])) ours += c.allyThreat[j];
    for (int i = 0; i < (int)c.foes.size(); ++i) if (shootsNow(c.foes[i])) theirs += c.foeThreat[i];
    auto any = [](const CombatUnit&) { return true; };
    // The share of the living `targets` that `shooter` sees now and `cells` would hide.
    auto hidden = [&](const CombatUnit& shooter, const std::vector<CombatUnit>& targets) {
        int seen = 0, lost = 0;
        for (const auto& t : targets) {
            if (t.isDead() || !c.eng.clearTerrainSight(shooter.pos, t.pos)) continue;
            ++seen;
            lost += cutsSight(shooter.pos, t.pos, cells);
        }
        return seen > 0 ? double(lost) / seen : 0.0;
    };
    double v = 0;
    for (int i = 0; i < (int)c.foes.size(); ++i) {
        const CombatUnit& e = c.foes[i];
        if (e.isDead()) continue;
        if (shootsNow(e)) {
            // A shooter that still sees someone simply shoots that one instead.
            if (effect.opaque && c.eng.canShoot(e) && hidden(e, c.own) >= 1.0) v += kFreed * c.foeThreat[i];
        } else if (ours > theirs && walksNextTo(c, e, c.own, worthShielding, {}) && !walksNextTo(c, e, c.own, worthShielding, cells))
            v += kLaneShut * c.foeThreat[i];
    }
    if (v <= 0) return 0;
    for (int j = 0; j < (int)c.own.size(); ++j) {
        const CombatUnit& a = c.own[j];
        if (a.isDead() || j == c.actorIdx) continue;
        if (shootsNow(a)) {
            if (effect.opaque) v -= kFreed * c.allyThreat[j] * hidden(a, c.foes);
        } else if (walksNextTo(c, a, c.foes, any, {}) && !walksNextTo(c, a, c.foes, any, cells))
            v -= kLaneShut * c.allyThreat[j];
    }
    return v;
}

// The obstacle on `cell` removed: wallValue the other way round. Worth our melee
// it lets through to an enemy this turn and the shots it gives back to our
// shooters; less the enemy melee it lets through to our shooters and
// characters, and the shots it gives back to theirs. A wall buys time: the side
// that shoots more leaves it standing.
double clearValue(const Ctx& c, HexCoord cell) {
    const auto* obstacle = c.eng.obstacleAt(cell);
    if (!obstacle) return 0;
    double ours = 0, theirs = 0;
    for (int j = 0; j < (int)c.own.size(); ++j) if (shootsNow(c.own[j])) ours += c.allyThreat[j];
    for (int i = 0; i < (int)c.foes.size(); ++i) if (shootsNow(c.foes[i])) theirs += c.foeThreat[i];
    if (ours > theirs) return 0;
    auto any = [](const CombatUnit&) { return true; };
    auto shown = [&](const CombatUnit& shooter, const std::vector<CombatUnit>& targets) {
        int alive = 0, gained = 0;
        for (const auto& t : targets) {
            if (t.isDead()) continue;
            ++alive;
            gained += opensSight(c, shooter.pos, t.pos, cell);
        }
        return alive > 0 ? double(gained) / alive : 0.0;
    };
    double v = 0;
    for (int j = 0; j < (int)c.own.size(); ++j) {
        const CombatUnit& a = c.own[j];
        if (a.isDead()) continue;
        if (shootsNow(a)) {
            if (obstacle->opaque) v += kFreed * c.allyThreat[j] * shown(a, c.foes);
        } else if (!walksNextTo(c, a, c.foes, any, {}) && walksNextTo(c, a, c.foes, any, {}, &cell))
            v += kLaneShut * c.allyThreat[j];
    }
    if (v <= 0) return 0;
    for (int i = 0; i < (int)c.foes.size(); ++i) {
        const CombatUnit& e = c.foes[i];
        if (e.isDead()) continue;
        if (shootsNow(e)) {
            if (obstacle->opaque) v -= kFreed * c.foeThreat[i] * shown(e, c.own);
        } else if (!walksNextTo(c, e, c.own, worthShielding, {}) && walksNextTo(c, e, c.own, worthShielding, {}, &cell))
            v -= kLaneShut * c.foeThreat[i];
    }
    return v;
}

// Every use of the actor's active abilities worth more than nothing.
void scoreAbilities(const Ctx& c, std::vector<CombatAI::Candidate>& out) {
    using T = AbilityDef::Target;
    using E = AbilityEffect::Type;
    const double stay = c.patience * positionValue(c, c.actor.pos) - c.dangerWeight * exposureAt(c, c.actor.pos, false)
                        + auraValueAt(c, c.actor.pos);
    for (const AbilityDef* def : c.actor.abilities) {
        if (def->kind != AbilityDef::Kind::Active) continue;
        const double chance = def->rollDie > 0 ? double(def->rollDie - def->rollSuccess + 1) / def->rollDie : 1.0;
        for (const HexCoord& target : c.eng.abilityTargets(def->id)) {
            int foe = -1;
            if (def->target == T::Enemy)
                for (int i = 0; i < (int)c.foes.size(); ++i)
                    if (!c.foes[i].isDead() && c.foes[i].pos == target) foe = i;
            double v = 0;
            for (const AbilityEffect& e : def->effects) {
                if (c.actor.scLevel < e.minLevel) continue;
                switch (e.type) {
                case E::Status: v += statusValue(c, *def, e, target); break;
                case E::Push:
                case E::Pull:
                    if (foe >= 0) {
                        const auto path = c.eng.shovePath(c.actor.pos, c.foes[foe], e.distance, e.type == E::Pull);
                        if (!path.empty()) v += shoveValue(c, foe, path.back());
                    } else if (def->target == T::Friend) {
                        for (int j = 0; j < (int)c.own.size(); ++j) {
                            if (j == c.actorIdx || c.own[j].isDead() || c.own[j].pos != target) continue;
                            const auto path = c.eng.shovePath(c.actor.pos, c.own[j], e.distance, e.type == E::Pull);
                            if (!path.empty()) v += friendShoveValue(c, j, path.back());
                        }
                    }
                    break;
                case E::PlaceObstacle: v += wallValue(c, e, c.eng.obstacleCells(e, target)); break;
                case E::ClearObstacle: v += clearValue(c, target); break;
                default: break;
                }
            }
            v *= chance;
            if (v <= 1e-9) continue;
            CombatAI::Candidate cand;
            cand.kind = CombatAI::Candidate::Kind::Ability;
            cand.hex = target;
            cand.target = foe;
            cand.ability = def->id;
            cand.free = !def->endsTurn;
            cand.score = cand.free ? v : v + stay;
            out.push_back(std::move(cand));
        }
    }
}
} // namespace

// ── Public ────────────────────────────────────────────────────────────────────

std::vector<CombatAI::Candidate> CombatAI::scoreActions(const CombatEngine& engine) {
    std::vector<Candidate> out;
    if (engine.isOver()) return out;
    Ctx c(engine);
    prepare(c);
    const HexCoord here = c.actor.pos;
    const double w = c.dangerWeight;

    // Attacks: a shot or strike from where we stand, or (melee) a walk to any
    // standing hex next to the target followed by a strike — one candidate
    // per (standing hex, target) pair.
    for (int i = 0; i < (int)c.foes.size(); ++i) {
        if (!engine.canAttack(i)) continue;
        std::vector<HexCoord> spots = c.shooter ? std::vector<HexCoord>{here}
                                                : engine.attackHexesFor(i);
        for (const HexCoord& from : spots) {
            const AttackPreview p = engine.previewAttackUnchecked(i, from);
            if (!p.valid) continue;
            const double gain = killValue(c, i, p.damage);
            double v = gain;
            if (p.retaliation) v -= lossValue(c, p.retaliationDamage.avg);
            // Like HoMM3 creatures, never refuse a fight outright: an engaged
            // stack that only defends deadlocks against another that does too.
            v = std::max(v, 0.15 * gain);
            const bool wipes = p.killsMin >= c.foes[i].count;
            // A volley on the way in weakens (or stops) the strike and what follows.
            const double alive = survivesVolley(c, from);
            v = v * alive + c.patience * alive * positionValue(c, from) - w * exposureAt(c, from, false, wipes ? i : -1);
            v -= reactionLoss(c, from);
            v += auraValueAt(c, from);
            out.push_back({Candidate::Kind::Attack, i, from, v});
        }
    }
    const bool canStrike = !out.empty();

    // Moves.  A shooter with a clear shot never walks away from it.
    bool anyShot = false;
    for (const auto& k : out)
        anyShot |= c.shooter && c.foes[k.target].pos.distanceTo(here) > 1;
    if (!anyShot) {
        for (const HexCoord& h : engine.reachableTiles()) {
            // Walking costs a little (less than one hex of approach), so
            // equal-value shuffling loses to holding but advancing does not.
            double v = c.patience * survivesVolley(c, h) * positionValue(c, h) - w * exposureAt(c, h, false)
                       - 0.3 * kApproach * c.ownThreat - reactionLoss(c, h) + auraValueAt(c, h);
            out.push_back({Candidate::Kind::Move, -1, h, v});
        }
    }

    // Hold position: same prospects as staying, a little less damage taken.
    // Defending while a strike is available is only a tie-breaker loser.
    const double stay = c.patience * positionValue(c, here);
    const double exposed = exposureAt(c, here, false);
    const double shielded = exposureAt(c, here, true);
    const double defend = canStrike ? stay - w * exposed - kCrowdPenalty * c.ownThreat
                                    : stay - w * shielded + kDefendShield * std::max(0.0, exposed - shielded);
    out.push_back({Candidate::Kind::Defend, -1, here, defend + auraValueAt(c, here)});
    scoreAbilities(c, out);
    return out;
}

CombatAI::Candidate CombatAI::chooseAction(CombatEngine& engine) {
    std::vector<Candidate> all = scoreActions(engine);
    // An ability that leaves the turn open is not a way to spend it (takeTurn uses those first).
    all.erase(std::remove_if(all.begin(), all.end(), [](const Candidate& a) { return a.free; }), all.end());
    if (all.empty()) return {};
    double best = all[0].score;
    for (const auto& a : all) best = std::max(best, a.score);
    double scale = std::abs(best);
    for (const auto& a : all) scale = std::max(scale, std::abs(a.score) * 0.25);
    scale = std::max(scale, 1e-6);

    // Softmax over the near-best pool: varied play, never a blunder.
    std::vector<const Candidate*> pool;
    std::vector<double> weights;
    for (const auto& a : all) {
        if (a.score < best - kPoolFraction * scale) continue;
        pool.push_back(&a);
        weights.push_back(std::exp((a.score - best) / (kTemperature * scale)));
    }
    const DiscreteIndex pick(weights.begin(), weights.end());
    return *pool[pick(engine.aiRng())];
}

namespace {

// The cheapest way from the active stack to a hex next to a living foe: an
// open hex costs a step, an obstacle also the turns it takes to break it; one
// that cannot be broken is a wall, and stacks are ignored (they move). The
// way runs from the first step to the goal; nothing if every foe is walled off.
std::optional<std::vector<HexCoord>> cheapestWay(const CombatEngine& engine) {
    const CombatUnit& actor = engine.activeUnit();
    const auto& foes = actor.isPlayer ? engine.enemyArmy().stacks : engine.playerArmy().stacks;
    const CombatMap& map = engine.map();
    std::unordered_set<HexCoord> goals;   // hexes next to a living foe
    for (const auto& f : foes)
        if (!f.isDead())
            for (int dir = 0; dir < 6; ++dir)
                if (map.inBounds(f.pos.neighbor(dir))) goals.insert(f.pos.neighbor(dir));
    if (goals.empty()) return std::nullopt;
    const double perTurn = std::max(1.0, CombatEngine::obstacleDamage(actor, true).avg);
    auto cost = [&](HexCoord h) {
        const auto* o = engine.obstacleAt(h);
        if (!o) return 1;
        if (o->maxHp <= 0) return -1;
        return 1 + static_cast<int>(std::ceil(o->hp / perTurn));
    };
    std::unordered_map<HexCoord, int> dist{{actor.pos, 0}};
    std::unordered_map<HexCoord, HexCoord> previous;
    using Entry = std::pair<int, HexCoord>;
    auto later = [](const Entry& a, const Entry& b) {
        if (a.first != b.first) return a.first > b.first;
        return a.second.q != b.second.q ? a.second.q > b.second.q : a.second.r > b.second.r;
    };
    std::priority_queue<Entry, std::vector<Entry>, decltype(later)> frontier(later);
    frontier.push({0, actor.pos});
    std::optional<HexCoord> reached;
    while (!frontier.empty()) {
        const auto [d, h] = frontier.top();
        frontier.pop();
        if (d > dist[h]) continue;
        if (goals.count(h)) { reached = h; break; }
        for (int dir = 0; dir < 6; ++dir) {
            const HexCoord n = h.neighbor(dir);
            const int step = map.inBounds(n) ? cost(n) : -1;
            if (step < 0) continue;
            auto it = dist.find(n);
            if (it != dist.end() && it->second <= d + step) continue;
            dist[n] = d + step;
            previous[n] = h;
            frontier.push({d + step, n});
        }
    }
    if (!reached) return std::nullopt;
    std::vector<HexCoord> way;
    for (HexCoord h = *reached; h != actor.pos; h = previous.at(h)) way.push_back(h);
    std::reverse(way.begin(), way.end());
    return way;
}

// Break the obstacle on `wall`, or walk toward it over open ground (hold if
// nothing is closer).
void breakThrough(CombatEngine& engine, HexCoord wall) {
    if (engine.doAttackObstacle(wall)) return;
    const CombatMap& map = engine.map();
    std::unordered_map<HexCoord, int> toWall;
    std::queue<HexCoord> frontier;
    frontier.push(wall);
    toWall[wall] = 0;
    while (!frontier.empty()) {
        const HexCoord h = frontier.front(); frontier.pop();
        for (int dir = 0; dir < 6; ++dir) {
            const HexCoord n = h.neighbor(dir);
            if (!map.inBounds(n) || engine.obstacleAt(n) || toWall.count(n)) continue;
            toWall[n] = toWall[h] + 1;
            frontier.push(n);
        }
    }
    const HexCoord here = engine.activeUnit().pos;
    HexCoord best = here;
    int bestDist = toWall.count(here) ? toWall[here] : kFar;
    for (const HexCoord& h : engine.reachableTiles())
        if (toWall.count(h) && toWall[h] < bestDist) { bestDist = toWall[h]; best = h; }
    if (best != here) engine.doMove(best);
    else engine.doDefend();
}

// A reckless stack's turn (UnitType::isReckless): strike the nearest enemy it
// can reach this turn; otherwise follow the cheapest way to the nearest enemy,
// breaking the first obstacle on it (through, not round, when that is cheaper),
// or walking as far along it as it can.
void charge(CombatEngine& engine) {
    const CombatUnit& actor = engine.activeUnit();
    const HexCoord here = actor.pos;
    const auto& foes = actor.isPlayer ? engine.enemyArmy().stacks : engine.playerArmy().stacks;
    int target = -1;
    for (int i = 0; i < static_cast<int>(foes.size()); ++i)
        if (engine.canAttack(i) && (target < 0 || foes[i].pos.distanceTo(here) < foes[target].pos.distanceTo(here)))
            target = i;
    if (target >= 0) {
        if (!engine.doAttackFrom(engine.bestAttackHex(target), target)) engine.doAttack(target);
        return;
    }
    const auto way = cheapestWay(engine);
    if (!way) { engine.doDefend(); return; }
    for (const HexCoord& h : *way)
        if (engine.obstacleAt(h)) { breakThrough(engine, h); return; }
    const auto reach = engine.reachableTiles();
    for (auto it = way->rbegin(); it != way->rend(); ++it)
        if (std::find(reach.begin(), reach.end(), *it) != reach.end()) { engine.doMove(*it); return; }
    // The way is held by stacks: get as close to its end as the field allows.
    const HexCoord goal = way->empty() ? here : way->back();
    HexCoord best = here;
    for (const HexCoord& h : reach)
        if (h.distanceTo(goal) < best.distanceTo(goal)) best = h;
    if (best != here) engine.doMove(best);
    else engine.doDefend();
}

} // namespace

std::optional<HexCoord> CombatAI::breachTarget(const CombatEngine& engine) {
    if (engine.isOver()) return std::nullopt;
    const CombatUnit& actor = engine.activeUnit();
    const auto& foes = actor.isPlayer ? engine.enemyArmy().stacks : engine.playerArmy().stacks;
    for (int i = 0; i < (int)foes.size(); ++i)
        if (engine.canAttack(i)) return std::nullopt;
    const CombatMap& map = engine.map();
    std::unordered_set<HexCoord> goals;   // hexes next to a living foe
    for (const auto& f : foes)
        if (!f.isDead())
            for (int dir = 0; dir < 6; ++dir)
                if (map.inBounds(f.pos.neighbor(dir))) goals.insert(f.pos.neighbor(dir));
    if (goals.empty()) return std::nullopt;
    // Can it get there around the obstacles? Then it walks (the scorer's job).
    std::unordered_set<HexCoord> open{actor.pos};
    std::queue<HexCoord> walk;
    walk.push(actor.pos);
    while (!walk.empty()) {
        const HexCoord h = walk.front(); walk.pop();
        if (goals.count(h)) return std::nullopt;
        for (int dir = 0; dir < 6; ++dir) {
            const HexCoord n = h.neighbor(dir);
            if (!map.inBounds(n) || engine.obstacleAt(n) || open.count(n)) continue;
            open.insert(n);
            walk.push(n);
        }
    }
    // The obstacle nearest the actor on the cheapest way to a goal.
    const auto way = cheapestWay(engine);
    if (!way) return std::nullopt;
    for (const HexCoord& h : *way)
        if (engine.obstacleAt(h)) return h;
    return std::nullopt;
}

void CombatAI::takeTurn(CombatEngine& engine) {
    if (engine.isOver()) return;
    if (engine.doMadTurn()) return;   // a mad stack goes for whatever is nearest
    // A reckless stack charges, whoever commands its side.
    if (engine.activeUnit().type->isReckless()) { charge(engine); return; }
    // The commander's spells (CombatEngine::castSpell) cost no turn: cast each as
    // soon as it can be, again each time its cooldown is over, while it would hit
    // a living enemy stack.
    {
        const bool side = engine.currentTurn().isPlayer;
        std::vector<std::string> ready;
        for (const auto& s : engine.spells(side))
            if (engine.canCastSpell(s.def->id)) ready.push_back(s.def->id);
        for (const auto& id : ready) {
            const auto& foes = (side ? engine.enemyArmy() : engine.playerArmy()).stacks;
            if (std::none_of(foes.begin(), foes.end(), [](const CombatUnit& u) { return !u.isDead(); })) break;
            engine.castSpell(id);
            if (engine.isOver()) return;
        }
    }
    // Abilities that leave the turn open come first, best first, each once
    // (a use puts it on cooldown for the turn, so this cannot go round).
    const int serial = engine.lastTurn().serial;
    for (int n = 0; n < 8; ++n) {
        const std::vector<Candidate> all = scoreActions(engine);
        const Candidate* best = nullptr;
        for (const auto& a : all)
            if (a.free && (!best || a.score > best->score)) best = &a;
        if (!best || !engine.useAbility(best->ability, best->hex)) break;
        if (engine.isOver() || engine.lastTurn().serial != serial) return;   // it ended the turn after all
    }
    // Walled off from every enemy: break through instead of idling (a stack
    // that can simply remove the obstacle does that).
    if (const auto wall = breachTarget(engine)) {
        for (const AbilityDef* def : engine.activeUnit().abilities)
            if (def->has(AbilityEffect::Type::ClearObstacle) && engine.useAbility(def->id, *wall)) return;
        breakThrough(engine, *wall);
        return;
    }
    const Candidate choice = chooseAction(engine);
    switch (choice.kind) {
    case Candidate::Kind::Attack:
        if (!engine.doAttackFrom(choice.hex, choice.target)) engine.doAttack(choice.target);
        return;
    case Candidate::Kind::Move:   engine.doMove(choice.hex);      return;
    case Candidate::Kind::Defend: engine.doDefend();              return;
    case Candidate::Kind::Ability:
        if (!engine.useAbility(choice.ability, choice.hex)) engine.doDefend();
        return;
    }
}
