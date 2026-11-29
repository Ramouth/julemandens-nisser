// test_random.cpp — the dice are the same on every platform. UniformInt and
// DiscreteIndex (core/Random.h) must give these numbers for these seeds on Linux,
// macOS and Windows alike; on libstdc++ they must also match the standard
// distributions the engine used before, roll for roll.
#include "test_runner.h"
#include "core/Random.h"
#include <climits>
#include <random>

namespace {

template <class Dist>
std::vector<long long> draws(const Dist& dist, uint32_t seed, int n = 12) {
    std::mt19937 rng(seed);
    std::vector<long long> out;
    for (int i = 0; i < n; ++i) out.push_back(static_cast<long long>(dist(rng)));
    return out;
}

using Row = std::vector<long long>;

} // namespace

SUITE("Random — UniformInt gives the same rolls on every platform") {
    CHECK(draws(UniformInt<int>(1, 6), 7) == Row({1, 2, 5, 2, 3, 6, 5, 3, 6, 2, 4, 2}));
    CHECK(draws(UniformInt<int>(0, 1), 7) == Row({0, 0, 1, 0, 0, 1, 1, 0, 1, 0, 1, 0}));
    CHECK(draws(UniformInt<int>(1, 100), 7) == Row({8, 23, 78, 32, 44, 98, 73, 46, 98, 31, 54, 27}));
    CHECK(draws(UniformInt<int>(-5, 5), 7) == Row({-5, -3, 3, -2, -1, 5, 2, 0, 5, -2, 0, -3}));
    CHECK(draws(UniformInt<int>(INT_MIN, INT_MAX), 7)
          == Row({-1819742033, -1171069756, 1202242073, -777508362, -264530365, 2053951699,
                  959775639, -190761369, 2052949340, -824578887, 165338510, -1014167017}));
    CHECK(draws(UniformInt<size_t>(0, 7), 7) == Row({0, 1, 6, 2, 3, 7, 5, 3, 7, 2, 4, 2}));
    CHECK(draws(UniformInt<int>(4, 4), 7) == Row(12, 4));
}

SUITE("Random — DiscreteIndex picks the same on every platform") {
    const std::vector<double> weights = {1.0, 2.5, 0.0, 3.0, 0.25};
    CHECK(draws(DiscreteIndex(weights.begin(), weights.end()), 7) == Row({1, 1, 4, 1, 1, 1, 0, 1, 0, 3, 3, 1}));
    // One weight: index 0, and the generator is left untouched.
    const std::vector<double> one = {5.0};
    std::mt19937 rng(7), same(7);
    CHECK(DiscreteIndex(one.begin(), one.end())(rng) == 0);
    CHECK(rng() == same());
}

#ifdef __GLIBCXX__
SUITE("Random — on libstdc++ they are the standard distributions, roll for roll") {
    int differ = 0;
    for (uint32_t seed = 1; seed <= 40; ++seed)
        for (const auto& [lo, hi] : std::vector<std::pair<int, int>>{{1, 6}, {0, 1}, {1, 100}, {-7, 3}, {2, 17},
                                                                    {0, 1000000}, {INT_MIN, INT_MAX}, {5, 5}}) {
            std::mt19937 a(seed), b(seed);
            std::uniform_int_distribution<int> want(lo, hi);
            const UniformInt<int> got(lo, hi);
            for (int i = 0; i < 500; ++i) differ += want(a) != got(b);
            differ += a() != b();   // and the same numbers were drawn
        }
    CHECK_EQ(differ, 0);

    int picks = 0;
    for (uint32_t seed = 1; seed <= 40; ++seed) {
        std::vector<double> w;
        for (uint32_t i = 0; i <= seed % 9; ++i) w.push_back(0.1 + (seed * 7 + i * 13) % 17);
        std::mt19937 a(seed), b(seed);
        std::discrete_distribution<int> want(w.begin(), w.end());
        const DiscreteIndex got(w.begin(), w.end());
        for (int i = 0; i < 500; ++i) picks += want(a) != got(b);
        picks += a() != b();
    }
    CHECK_EQ(picks, 0);
}
#endif
