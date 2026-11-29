#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <numeric>
#include <stdexcept>
#include <vector>

/*
 * UniformInt, DiscreteIndex — std::uniform_int_distribution and
 * std::discrete_distribution with one algorithm on every platform.
 *
 * The standard fixes std::mt19937's numbers but leaves the distributions to the
 * library: libstdc++ (Linux), libc++ (macOS) and MSVC's STL turn the same
 * numbers into different rolls, so one seed would play a different battle on
 * each system. These are libstdc++'s algorithms for a 32-bit generator, so
 * Linux keeps every roll it had (tests/test_random.cpp compares them there).
 */

// libstdc++'s uniform_int_distribution<T>: Lemire's multiply-and-reject for a span
// below 2^32, the raw number for exactly 2^32. Wider spans are refused.
template <class T>
class UniformInt {
public:
    UniformInt(T lo, T hi) : m_lo(lo), m_hi(hi) {}

    template <class Rng>
    T operator()(Rng& rng) const {
        static_assert(Rng::min() == 0 && Rng::max() == 0xFFFFFFFFu, "a 32-bit generator such as std::mt19937");
        const uint64_t span = static_cast<uint64_t>(m_hi) - static_cast<uint64_t>(m_lo);
        uint64_t value;
        if (span < 0xFFFFFFFFu) {
            const uint32_t count = static_cast<uint32_t>(span + 1);
            uint64_t product = static_cast<uint64_t>(rng()) * count;
            uint32_t low = static_cast<uint32_t>(product);
            if (low < count) {
                const uint32_t threshold = (0u - count) % count;
                while (low < threshold) {
                    product = static_cast<uint64_t>(rng()) * count;
                    low = static_cast<uint32_t>(product);
                }
            }
            value = product >> 32;
        } else if (span == 0xFFFFFFFFu) {
            value = static_cast<uint64_t>(rng());
        } else {
            throw std::out_of_range("UniformInt: a span wider than 32 bits");
        }
        return static_cast<T>(value + static_cast<uint64_t>(m_lo));
    }

private:
    T m_lo, m_hi;
};

// libstdc++'s discrete_distribution<int>: weights normalised and summed in order,
// one generate_canonical<double> draw (two 32-bit numbers), the first cumulative
// probability not below it. Fewer than two weights: 0, and no number is drawn.
class DiscreteIndex {
public:
    template <class It>
    DiscreteIndex(It first, It last) : m_cumulative(first, last) {
        if (m_cumulative.size() < 2) { m_cumulative.clear(); return; }
        const double sum = std::accumulate(m_cumulative.begin(), m_cumulative.end(), 0.0);
        for (double& p : m_cumulative) p /= sum;
        std::partial_sum(m_cumulative.begin(), m_cumulative.end(), m_cumulative.begin());
        m_cumulative.back() = 1.0;
    }

    template <class Rng>
    int operator()(Rng& rng) const {
        static_assert(Rng::min() == 0 && Rng::max() == 0xFFFFFFFFu, "a 32-bit generator such as std::mt19937");
        if (m_cumulative.empty()) return 0;
        double sum = static_cast<double>(rng());
        sum += static_cast<double>(rng()) * 4294967296.0;
        double p = sum / 18446744073709551616.0;
        if (p >= 1.0) p = std::nextafter(1.0, 0.0);
        return static_cast<int>(std::lower_bound(m_cumulative.begin(), m_cumulative.end(), p) - m_cumulative.begin());
    }

private:
    std::vector<double> m_cumulative;
};
