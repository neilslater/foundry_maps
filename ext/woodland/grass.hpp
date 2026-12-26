#pragma once
#include "fields.hpp"
#include <random>
namespace woodland {
constexpr int N = 4000, W = 800;
using byte_t = unsigned char;
struct Grass {
  unsigned salt;
  double mix(double a, double b, double f) { return a + f * (b - a); }

  double hashv(int x, int y) {
    unsigned v = salt + unsigned(x) * 312181u + unsigned(y) * 177301u;
    v ^= v >> 16;
    v *= 0x7feb352du;
    v ^= v >> 15;
    v *= 0x846ca68bu;
    v ^= v >> 16;
    return v / 4294967296. - .5;
  }
  double noise(double x, double y, double period) {
    x = x / period + period;
    y = y / period + period;
    int i = int(x), j = int(y);
    double f = smooth(x - i), g = smooth(y - j);
    return mix(mix(hashv(i, j), hashv(i + 1, j), f),
               mix(hashv(i, j + 1), hashv(i + 1, j + 1), f), g);
  }
  byte_t channel(double c) { return byte_t(clamp(c, 0., 255.)); }
  void render(byte_t *rgba, const byte_t *exposure, const byte_t *blocked,
              const byte_t *verge, double pref, double coverage) {
    mt19937 gen(salt);
    auto unit = [&]() { return gen() / 4294967296.; };
    auto interp = [this](const byte_t *data, int x, int y) {
      double u = clamp((x - 2.) / 5, 0., 798.999),
             v = clamp((y - 2.) / 5, 0., 798.999);
      int i = int(u), j = int(v), b = j * W + i;
      return mix(mix(data[b], data[b + 1], u - i),
                 mix(data[b + W], data[b + W + 1], u - i), v - j) /
             255.;
    };
    vector<float> score(N * N), ordered;
    ordered.reserve(N * N);
    for (int y = 0; y < N; y++)
      for (int x = 0; x < N; x++) {
        int k = (y / 5) * W + x / 5;
        if (blocked[k])
          continue;
        double light = interp(exposure, x, y);
        double a = noise(x, y, 218), h = noise(x, y, 74), m = noise(x, y, 22),
               s = noise(x, y, 7), r = unit() - .5;
        score[y * N + x] = pref * (light - .5) + 0.44 * a + 0.37 * h +
                           0.25 * m + 0.17 * s + 0.11 * r -
                           1.2 * interp(verge, x, y);
        ordered.push_back(score[y * N + x]);
        double warmth = noise(x, y, 134);
        double val = 44 * light + 15 * a + 26 * h + 34 * m + 34 * s + 43 * r;
        auto p = &rgba[(y * N + x) * 4];
        p[0] = channel(47 + val + 23 * warmth);
        p[1] = channel(67 + val + 10 * warmth);
        p[2] = channel(22 + .44 * val - 9 * warmth);
        p[3] = 255;
      }
    // Local sprays of fine blades with a shared root and a shift from dark base
    // to light tip.
    for (int trial = 0; trial < 600000; trial++) {
      int x = int(unit() * N), y = int(unit() * N);
      auto q = &rgba[(y * N + x) * 4];
      if (!q[3])
        continue;
      double angle = unit() * 6.283, shade = unit() * 45 - 20;
      double base[3] = {double(q[0]), double(q[1]), double(q[2])};
      for (int i = 0; i < 6; i++) {
        double t = angle + unit() * 4.6, dx = cos(t), dy = sin(t),
               len = 3 + unit() * 11;
        double delta = shade + unit() * 38 - 16;
        for (int j = 0; j < len; j++) {
          int px = int(x + j * dx), py = int(y + j * dy);
          if (px < 0 || py < 0 || px >= N || py >= N)
            continue;
          auto p = &rgba[(py * N + px) * 4];
          if (!p[3])
            continue;
          double boost = delta + 58 * (j / len - .28);
          for (int c = 0; c < 3; c++)
            p[c] =
                channel(mix(p[c], base[c] + (c == 2 ? .47 : 1) * boost, .68));
        }
      }
    }

    auto target = size_t(round(coverage * ordered.size()));
    double threshold = 0;
    if (target && target < ordered.size()) {
      auto it = ordered.end() - target;
      nth_element(ordered.begin(), it, ordered.end());
      threshold = *it;
    }

    for (int i = 0; i < N * N; i++) {
      if (!rgba[4 * i + 3] || !target) {
        rgba[4 * i + 3] = 0;
        continue;
      }
      double x = score[i] - threshold;
      double t = target == ordered.size() ? 1 : smooth((x + .185) / .37);
      rgba[4 * i + 3] =
          channel(round(t < .5 ? t * 255 : 127.5 + (t - .5) * 179));
    }
  }
};
} // namespace woodland
