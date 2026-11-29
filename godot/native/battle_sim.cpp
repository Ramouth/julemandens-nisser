// battle_sim — the balance bench's command line (BattleLab): CombatAI plays
// both sides, seeded, many times.
//
//   battle_sim <data_dir> '<army>' '<guards>' [runs] [options]
//       The army on the player side against the guards. Prints the win rate,
//       average rounds, and how often a special character of the army fell.
//       --swap    play every game from both start zones as well, and print each
//                 half, the two combined, and how much the start zone is worth.
//       HOLD=1 in the environment (not with --swap): the army's special
//       characters only defend (a player who keeps them behind the line).
//
//   battle_sim <data_dir> mirror '<army>' [runs] [options]
//       The army against itself: how often the player zone's side wins, with the
//       noise to expect (two standard deviations). 50% = the start zone gives
//       nothing; a layout that is its own image (FieldSymmetry) must measure so.
//
//   battle_sim <data_dir> worth '<base army>' '<class entry>' [runs] [options]
//       What a class character is worth in gold: the extra troops G (the base
//       army's own stacks, grown in proportion) for which base + character
//       against base + G is an even fight, both sides swapped. Prints G, and
//       its spread over --repeats searches with different seeds (default 5).
//
//   battle_sim <data_dir> abilities '<army>' '<guards>' [runs] [options]
//       What the AI does with every active ability in either army: uses per
//       battle by each side, the share of battles it was used in at all, and,
//       of the carriers' turns it was not used on, why (BattleLab's AbilityUse).
//
// Armies are CombatSession's JSON: [{"id": "woad_runner", "count": 20},
//   {"id": "ushari", "level": 3, "companion": true},
//   {"class": "cruth_defender", "level": 2, "branches": ["wall"]}]   (ArmyRule: 7 slots)
// Options: --seed N (default 1)   --layout <combat_layouts.json id> (default field)
//          --abilities <file> --classes <file>   read on top of the data dir
//          --layouts <file>   layouts read instead of the data dir's (same schema)
//          --repeats N (worth)
//          --spells id[,id]   the commander of the first army carries these battle
//                             spells (spells.json; CombatAI casts them): plain runs,
//                             --swap, mirror (both sides then) and abilities
// Default runs: 200 (each way with --swap or worth).
#include "combat_session.h"
#include "combat/BattleLab.h"
#include "combat/CombatAI.h"
#include <cmath>
#include <cstdlib>
#include <fstream>
#include <iomanip>
#include <sstream>
#include <iostream>

using Json = CombatSession::Json;

namespace {

int usage() {
    std::cerr << "usage: battle_sim <data_dir> '<army>' '<guards>' [runs] [--swap] [--seed N] [--layout id]\n"
                 "                  [--spells id,id]\n"
                 "                  [--abilities file] [--classes file]\n"
                 "                  [--layouts file]\n"
                 "       battle_sim <data_dir> mirror '<army>' [runs] [...]\n"
                 "       battle_sim <data_dir> abilities '<army>' '<guards>' [runs] [...]\n"
                 "       battle_sim <data_dir> worth '<base army>' '<class entry>' [runs] [--repeats N] [...]\n";
    return 2;
}

std::string percent(double rate) {
    std::ostringstream out;
    out << std::fixed << std::setprecision(1) << rate * 100 << "%";
    return out.str();
}

void line(const char* label, const MatchTally& t) {
    std::cout << label << "win " << t.wins << "/" << t.runs << " (" << percent(t.winRate()) << ")";
    if (t.unfinished) std::cout << "  unfinished " << t.unfinished;
    std::cout << "  avg rounds " << std::fixed << std::setprecision(1) << t.avgRounds();
    if (t.specialFell) std::cout << "  a special character fell " << t.specialFell << "/" << t.runs;
    std::cout << "\n";
}

// The old plain run, with HOLD: companions of the army only defend.
int holdRun(const ResourceManager& resources, const ArmySpec& a, const ArmySpec& b, const CombatLayout& layout,
            int runs, uint32_t seed) {
    CombatArmy player, enemy;
    if (auto e = buildArmy(a, resources, true, player)) { std::cerr << *e << "\n"; return 1; }
    if (auto e = buildArmy(b, resources, false, enemy)) { std::cerr << *e << "\n"; return 1; }
    int wins = 0, fell = 0;
    long rounds = 0;
    std::cout.setstate(std::ios::failbit);
    for (int i = 0; i < runs; ++i) {
        CombatEngine engine(player, enemy, 6, seed + static_cast<uint32_t>(i), layout, &resources.abilities());
        for (int n = 0; n < 4000 && !engine.isOver(); ++n) {
            if (engine.currentTurn().isPlayer && engine.activeUnit().isSpecialCharacter && !engine.activeUnit().mad)
                engine.doDefend();
            else CombatAI::takeTurn(engine);
        }
        wins += engine.result() == CombatResult::PlayerWon;
        rounds += engine.roundNumber();
        for (const auto& u : engine.playerArmy().stacks)
            if (u.isSpecialCharacter && u.isDead()) { ++fell; break; }
    }
    std::cout.clear();
    std::cout << "win " << wins << "/" << runs << " (" << percent(double(wins) / runs) << ")  avg rounds "
              << std::fixed << std::setprecision(1) << double(rounds) / runs << "  (special characters held back)";
    if (fell) std::cout << "  a special character fell " << fell << "/" << runs;
    std::cout << "\n";
    return 0;
}

} // namespace

int main(int argc, char** argv) {
    std::vector<std::string> args;
    std::string layoutId = "field", abilitiesFile, classesFile, layoutsFile, spellIds;
    uint32_t seed = 1;
    int repeats = 5;
    bool swap = false;
    try {
        for (int i = 1; i < argc; ++i) {
            const std::string a = argv[i];
            auto value = [&] { if (i + 1 >= argc) throw std::runtime_error(a + " needs a value"); return std::string(argv[++i]); };
            if (a == "--swap") swap = true;
            else if (a == "--seed") seed = static_cast<uint32_t>(std::stoul(value()));
            else if (a == "--layout") layoutId = value();
            else if (a == "--abilities") abilitiesFile = value();
            else if (a == "--classes") classesFile = value();
            else if (a == "--layouts") layoutsFile = value();
            else if (a == "--spells") spellIds = value();
            else if (a == "--repeats") repeats = std::max(1, std::stoi(value()));
            else args.push_back(a);
        }
        if (args.size() < 3) return usage();
        const bool worthMode = args[1] == "worth";
        const bool mirrorMode = args[1] == "mirror";
        const bool abilityMode = args[1] == "abilities";
        if (abilityMode && args.size() < 4) return usage();
        if (worthMode && args.size() < 4) return usage();

        ResourceManager resources;
        if (auto e = resources.load(args[0])) { std::cerr << *e << "\n"; return 1; }
        if (!abilitiesFile.empty()) if (auto e = resources.loadAbilitiesFile(abilitiesFile)) { std::cerr << *e << "\n"; return 1; }
        if (!classesFile.empty())   if (auto e = resources.loadScClassesFile(classesFile))   { std::cerr << *e << "\n"; return 1; }
        CombatLayouts own;
        if (!layoutsFile.empty()) {
            std::ifstream file(layoutsFile);
            std::stringstream text;
            text << file.rdbuf();
            if (!file.is_open()) { std::cerr << "Cannot read " << layoutsFile << "\n"; return 1; }
            if (auto e = parseCombatLayouts(text.str(), own)) { std::cerr << layoutsFile << ": " << *e << "\n"; return 1; }
        }
        const CombatLayout* shape = (layoutsFile.empty() ? resources.combatLayouts() : own).find(layoutId);
        if (!shape && layoutId != "field") { std::cerr << "Unknown combat layout: " << layoutId << "\n"; return 1; }
        const CombatLayout layout = shape ? *shape : CombatLayout::field();
        std::string error;
        // The first army as its JSON says, plus the commander's spells.
        auto firstArmy = [&](const std::string& text) {
            ArmySpec spec = CombatSession::army_spec(Json::parse(text));
            std::stringstream list(spellIds);
            for (std::string id; std::getline(list, id, ',');) if (!id.empty()) spec.spells.push_back(id);
            return spec;
        };

        if (worthMode) {
            const ArmySpec base = CombatSession::army_spec(Json::parse(args[2]));
            const ArmySpec one = CombatSession::army_spec(Json::array({Json::parse(args[3])}));
            const int runs = args.size() > 4 ? std::stoi(args[4]) : 200;
            if (one.pieces[0].kind != ArmyPiece::Kind::ClassCharacter) { std::cerr << "worth prices a class entry: {\"class\", \"level\", \"branches\"}\n"; return 1; }
            const SCClassDef* cls = resources.scClass(one.pieces[0].id);
            if (!cls) { std::cerr << "Unknown special character class: " << one.pieces[0].id << "\n"; return 1; }
            std::cout << "worth of " << cls->id << " (" << cls->faction << " " << cls->style << ", level " << one.pieces[0].level
                      << ") beside a base army of " << base.gold(resources) << " gold, layout " << layout.id << " "
                      << layout.width << "x" << layout.height << ", " << runs << " battles each way per step\n";
            std::vector<double> found;
            for (int k = 0; k < repeats; ++k) {
                const WorthResult w = BattleLab::worth(resources, base, one.pieces[0], layout, runs, seed + 100003u * k, &error);
                if (!error.empty()) { std::cerr << error << "\n"; return 1; }
                std::cout << "  seed " << seed + 100003u * k << ": " << (w.bounded ? "" : "more than ") << w.gold << " gold  (win rate there "
                          << percent(w.winRate) << ", " << w.battles << " battles)\n";
                found.push_back(w.gold);
            }
            double mean = 0, lo = found[0], hi = found[0], var = 0;
            for (double g : found) { mean += g; lo = std::min(lo, g); hi = std::max(hi, g); }
            mean /= found.size();
            for (double g : found) var += (g - mean) * (g - mean);
            const double sd = found.size() > 1 ? std::sqrt(var / (found.size() - 1)) : 0;
            std::cout << "worth " << std::lround(mean) << " gold  (spread over " << found.size() << " searches: " << std::lround(lo)
                      << ".." << std::lround(hi) << ", sd " << std::lround(sd) << ");  hire price in data: "
                      << cls->unit.cost[Resource::Gold] << " gold\n";
            return 0;
        }

        if (abilityMode) {
            const ArmySpec army = firstArmy(args[2]);
            const ArmySpec guards = CombatSession::army_spec(Json::parse(args[3]));
            const int runs = args.size() > 4 ? std::stoi(args[4]) : 200;
            const AbilityTally t = BattleLab::abilityUse(resources, army, guards, layout, runs, seed, &error);
            if (!error.empty()) { std::cerr << error << "\n"; return 1; }
            std::cout << "ability use, layout " << layout.id << " " << layout.width << "x" << layout.height << ", " << t.battles
                      << " battles (uses per battle; share of battles with a use; of the carriers' turns without one, why)\n";
            for (const auto& [id, u] : t.byId) {
                const double n = std::max(1, t.battles), idle = std::max(1, u.turns - u.total());
                std::cout << "  " << std::left << std::setw(20) << id << std::right << std::fixed << std::setprecision(2)
                          << " army " << u.uses[0] / n << " (" << percent(u.battles[0] / n) << ")"
                          << "  guards " << u.uses[1] / n << " (" << percent(u.battles[1] / n) << ")"
                          << "  | cooldown " << percent(u.onCooldown / idle) << " engaged " << percent(u.engaged / idle)
                          << " no target " << percent(u.noTarget / idle) << " worthless " << percent(u.worthless / idle)
                          << " outscored " << percent(u.outscored / idle) << "\n";
            }
            return 0;
        }

        if (mirrorMode) {
            const ArmySpec army = firstArmy(args[2]);
            const int runs = args.size() > 3 ? std::stoi(args[3]) : 1000;
            const MatchTally t = BattleLab::playMatch(resources, army, army, layout, runs, seed, &error);
            if (!error.empty()) { std::cerr << error << "\n"; return 1; }
            const auto wrong = symmetryProblem(layout);
            const double noise = 2 * std::sqrt(0.25 / std::max(1, t.runs));
            std::cout << "mirror match, layout " << layout.id << " " << layout.width << "x" << layout.height
                      << (wrong ? " (NOT its own image: " + *wrong + ")" : " (its own image)") << ", " << t.runs
                      << " battles: the player zone's side wins " << percent(t.winRate()) << " (+-" << percent(noise)
                      << " is noise";
            if (t.unfinished) std::cout << "; " << t.unfinished << " unfinished";
            std::cout << "), avg rounds " << std::fixed << std::setprecision(1) << t.avgRounds() << "\n";
            return 0;
        }

        const ArmySpec army = firstArmy(args[1]);
        const ArmySpec guards = CombatSession::army_spec(Json::parse(args[2]));
        const int runs = args.size() > 3 ? std::stoi(args[3]) : 200;
        if (std::getenv("HOLD") && !swap) return holdRun(resources, army, guards, layout, runs, seed);
        if (!swap) {
            const MatchTally t = BattleLab::playMatch(resources, army, guards, layout, runs, seed, &error);
            if (!error.empty()) { std::cerr << error << "\n"; return 1; }
            line("", t);
            return 0;
        }
        const SideSwap s = BattleLab::playBothSides(resources, army, guards, layout, runs, seed, &error);
        if (!error.empty()) { std::cerr << error << "\n"; return 1; }
        line("army in the player zone: ", s.asPlayer);
        line("army in the enemy zone:  ", s.asEnemy);
        std::cout << "combined: army wins " << percent(s.combined()) << " over " << 2 * runs << " battles;  the player zone's side wins "
                  << percent(s.playerSideRate()) << " (50% = the start zone gives nothing)\n";
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "battle_sim: " << e.what() << "\n";
        return 1;
    }
}
