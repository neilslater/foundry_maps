#pragma once
#include "curves.hpp"
#include <cstdint>
namespace woodland {
using Mask = vector<uint8_t>;
using Grid = vector<float>;
// Distance in squares, sampled at cell centres. The nearest projection
// also defines arc length and lateral distance for the worn tracks.
struct Field {
  int scale, n;
  Grid depth, arc, lateral;
  Field(int k, bool detail = false)
      : scale(k), n(40 * k), depth(n * n, -3), arc(detail ? n * n : 0),
        lateral(arc.size()) {}
  void stroke(Point a, Point b, double half, double start, double pad) {
    Point v = b - a;
    double length = abs(v);
    if (length == 0)
      return;
    Point t = v / length;
    double reach = half + pad;
    auto lo = [&](double val) { return max(0, int((val - reach) * scale)); };
    auto hi = [&](double val) {
      return min(n - 1, int((val + reach) * scale));
    };
    int left = lo(min(a.real(), b.real())), right = hi(max(a.real(), b.real()));
    for (int y = lo(min(a.imag(), b.imag())); y <= hi(max(a.imag(), b.imag()));
         y++) {
      double dy = (y + .5) / scale - a.imag();
      for (int x = left; x <= right; x++) {
        double dx = (x + .5) / scale - a.real();
        int i = y * n + x;
        double z = clamp(dx * t.real() + dy * t.imag(), 0., length);
        double u = dx - t.real() * z, w = dy - t.imag() * z, d2 = u * u + w * w;
        if (d2 >= (half - depth[i]) * (half - depth[i]))
          continue;
        depth[i] = half - sqrt(d2);
        if (!arc.empty()) {
          arc[i] = start + z;
          lateral[i] = dy * t.real() - dx * t.imag();
        }
      }
    }
  }
  double interp(double x, double y) const {
    x = clamp(x, 0., n - 1.000001);
    y = clamp(y, 0., n - 1.000001);
    int i = int(y) * n + int(x);
    double f = x - int(x), g = y - int(y);
    return (1 - g) * ((1 - f) * depth[i] + f * depth[i + 1]) +
           g * ((1 - f) * depth[i + n] + f * depth[i + n + 1]);
  }
  Mask mask() const {
    if (scale == 10) {
      Mask result(depth.size());
      transform(depth.begin(), depth.end(), result.begin(),
                [](float d) { return d >= 0 ? 255 : 0; });
      return result;
    }
    Mask result(800 * 800);
    for (int y = 0; y < 800; y++)
      for (int x = 0; x < 800; x++) {
        double a = (x + .5) * 1.25 - .5, b = (y + .5) * 1.25 - .5;
        double v = interp(a, b);
        int count = v >= 0 ? 25 : 0;
        if (abs(v) < .06) {
          count = 0;
          for (int j = -2; j <= 2; j++)
            for (int k = -2; k <= 2; k++)
              count += interp(a + j * .25, b + k * .25) >= 0;
        }
        result[y * 800 + x] = count >= 13 ? 255 : 0;
      }
    return result;
  }
};
// Monotone obstacle solve. Project every update onto the original union,
// so junction smoothing can only widen a route. Edge weights vanish before
// the boundary, including when two arms share a long approach.
inline int relax(Field &field, const Grid &second, Point m, double width) {
  int n = field.n, k = field.scale;
  Grid original = field.depth;
  vector<int> active;
  vector<double> weight(n * n), u(n * n);
  bool shared = false;
  for (int i = 0; i < n * n; i++)
    if (second[i] >= 0 &&
        abs(Point(i % n + .5, i / n + .5) / double(k) - m) > width + .7) {
      shared = true;
      break;
    }
  for (int i = 0; i < n * n; i++) {
    double r = abs(Point(i % n + .5, i / n + .5) / double(k) - m);
    original[i] = max(original[i], float(width * .5 - r));
    u[i] = original[i];
    double length = 1.05 * width * smooth((width + 3 - r) / 2.25);
    if (shared)
      length = max(length, .65 * smooth((second[i] + 1.6) / 1.5) *
                               smooth((17 - r) / 2));
    if (length > .0001 && i > n && i < n * n - n && i % n > 0 &&
        i % n < n - 1) {
      active.push_back(i);
      weight[i] = 1 / (length * length * k * k);
    }
  }
  double omega = 2 / (1 + 5. / (k * width * 2));
  for (int it = 1; it <= 2000; it++) {
    double res = 0;
    for (int i : active) {
      double b = weight[i];
      double target =
          (b * original[i] + u[i - 1] + u[i + 1] + u[i - n] + u[i + n]) /
          (4 + b);
      double v = max(double(original[i]), u[i] + omega * (target - u[i]));
      res = max(res, abs(v - u[i]));
      u[i] = v;
    }
    if (res < .000002) {
      for (int i : active) {
        if (!field.arc.empty() && u[i] > field.depth[i] + .02)
          field.arc[i] = -1;
        field.depth[i] = u[i];
      }
      return it;
    }
  }
  throw runtime_error("junction convergence");
}
inline void flood(Mask &bits, int n, int origin, bool diagonal) {
  vector<int> stack{origin};
  bits[origin] = 0;
  while (!stack.empty()) {
    int i = stack.back();
    stack.pop_back();
    for (int y = max(0, i / n - 1); y <= min(n - 1, i / n + 1); y++)
      for (int x = max(0, i % n - 1); x <= min(n - 1, i % n + 1); x++) {
        int j = y * n + x;
        if (bits[j] && (diagonal || x == i % n || y == i / n)) {
          stack.push_back(j);
          bits[j] = 0;
        }
      }
  }
}
inline bool connected(Mask bits, int n, int origin, bool diagonal = false) {
  if (!bits[origin])
    return false;
  flood(bits, n, origin, diagonal);
  return find(bits.begin(), bits.end(), 255) == bits.end();
}
inline bool pockets(const Mask &area, int n) {
  // One extra border connects the exterior even when paths divide the map.
  Mask outside((n + 2) * (n + 2), 255);
  for (int i = 0; i < n * n; i++)
    if (area[i])
      outside[(i / n + 1) * (n + 2) + i % n + 1] = 0;
  return !connected(std::move(outside), n + 2, 0, true);
}
struct Layout {
  vector<Arm> arms;
  Point meeting;
  bool direct = false, junction = false;
  double width = 0;
  vector<Mask> masks;
  Mask area, clearing, depth, detail;
  int iterations = 0;
  void trace(double angle, double radius, double turn) {
    if (arms.empty()) {
      area.resize(640000);
      clearing = area;
      return;
    }
    Point origin(20, 20), ray = polar(1., angle * 2 * pi);
    meeting = origin + ray * (.05 * edgeDistance(origin, ray) * sqrt(radius));
    for (auto &arm : arms) {
      arm.boundary(meeting);
      width = max(arm.width, width);
    }
    direct = arms.size() == 2 && arms[0].wind == arms[1].wind &&
             arms[0].width == arms[1].width;
    junction = !direct && arms.size() > 1;
    if (direct) {
      auto t = unit(unit(arms[0].end - meeting) - unit(arms[1].end - meeting));
      arms[0].tangent = t;
      arms[1].tangent = -t;
    }
    bool fan = arms.size() == 6 && arms[0].wind > .75;
    double gap = 0, prev = arms.back().bearing - 360;
    for (auto &arm : arms) {
      fan = fan && arm.wind == arms[0].wind && arm.width == arms[0].width;
      gap = max(gap, arm.bearing - prev);
      prev = arm.bearing;
    }
    bool inside = true;
    for (auto &arm : arms) {
      arm.shape(meeting, fan && gap >= 240 ? (turn < .5 ? 1 : -1) : 0);
      inside &= arm.sample(meeting);
    }
    if (!inside)
      throw runtime_error("canvas");
    for (auto &arm : arms) {
      if (arm.peak * arm.width >= 1)
        throw runtime_error("curvature");
      arm.clearance = separation(arm.path, arm.width);
      if (arm.clearance < arm.width + .11)
        throw runtime_error("clearance");
    }
    if (direct) {
      Line line(arms[0].path.rbegin(), arms[0].path.rend());
      line.insert(line.end(), arms[1].path.begin() + 1, arms[1].path.end());
      double distance = separation(line, width);
      arms[0].clearance = arms[1].clearance = distance;
      if (distance < width + .11)
        throw runtime_error("turn clearance");
    }
    for (size_t i = 0; i < arms.size(); i++)
      for (size_t j = 0; j < i; j++)
        if (crossing(arms[i].path, arms[j].path))
          throw runtime_error("crossing");
    if (junction)
      raster(10);
    raster(25);
  }
  void raster(int k) {
    bool fine = k == 25;
    Field field(k, fine);
    Grid second(field.depth.size(), -3);
    masks.clear();
    vector<Mask> tails;
    int n = fine ? 800 : 400;
    int center =
        int(meeting.imag() * n / 40) * n + int(meeting.real() * n / 40);
    for (auto &arm : arms) {
      Field local(k, fine), tail(k);
      double s = 0;
      for (size_t j = 1; j < arm.path.size(); j++) {
        Point a = arm.path[j - 1], b = arm.path[j];
        double len = abs(b - a);
        local.stroke(a, b, arm.width * .5, s, junction ? 3.0 : .85);
        if (junction && s + len > arm.length - 3)
          tail.stroke(a + unit(b - a) * max(0., arm.length - 3 - s), b,
                      arm.width * .5, 0, .09);
        s += len;
      }
      masks.push_back(local.mask());
      if (!connected(masks.back(), n, center))
        throw runtime_error("arm disconnected");
      if (junction)
        tails.push_back(tail.mask());
      for (size_t i = 0; i < field.depth.size(); i++) {
        second[i] = max(second[i], min(field.depth[i], local.depth[i]));
        if (local.depth[i] <= field.depth[i])
          continue;
        field.depth[i] = local.depth[i];
        if (fine) {
          field.arc[i] =
              direct && masks.size() == 1 ? -local.arc[i] : local.arc[i];
          field.lateral[i] = direct && masks.size() == 1 ? -local.lateral[i]
                                                         : local.lateral[i];
        }
      }
    }
    if (junction) {
      for (size_t i = 0; i < masks.size(); i++)
        for (size_t j = 0; j < i; j++) {
          Mask pair(n * n);
          for (int p = 0; p < n * n; p++) {
            pair[p] = masks[i][p] & masks[j][p];
            if ((tails[i][p] & masks[j][p]) || (tails[j][p] & masks[i][p]))
              throw runtime_error("entrance");
          }
          if (!connected(std::move(pair), n, center, true))
            throw runtime_error("rejoin");
        }
      iterations = relax(field, second, meeting, width);
    }
    area = field.mask();
    if (!connected(area, n, center))
      throw runtime_error("disconnected");
    if (pockets(area, n))
      throw runtime_error("pocket");
    if (!fine)
      return;
    clearing = area;
    for (auto &mask : masks)
      for (int j = 0; j < n * n; j++)
        if (mask[j])
          clearing[j] = 0;
    tracks(field);
  }
  void tracks(const Field &field) {
    depth.resize(field.depth.size());
    detail.resize(depth.size());
    for (size_t i = 0; i < depth.size(); i++) {
      double d = 100 * field.depth[i], s = 100 * field.arc[i];
      depth[i] = clamp(round(d + 80), 0., 255.);
      if (d < 18 || (junction && s < 0))
        continue;
      if (direct)
        s += arms[0].length * 100;
      double fade = junction ? smooth((s - width * 57.5) / 200.) : 1;
      double u = 100 * field.lateral[i], lane = round(u / 35);
      double v = u - lane * 35 - 3 * sin(s * .032 + lane * 7) -
                 1.4 * sin(s * .071 + lane * 13);
      double power = .5 + .35 * sin(s * .042 + lane * 18) +
                     .28 * cos(s * .073 + lane * 5.3);
      detail[i] = round(255 * .15 * fade * smooth((d - 18) / 17) *
                        clamp(power, 0., 1.) * exp(-v * v / 11));
    }
  }
};
} // namespace woodland
