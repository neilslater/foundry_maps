// All distances in grid squares. Curves start at the common meeting.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <complex>
#include <sstream>
#include <stdexcept>
#include <vector>
namespace woodland {
using namespace std;
using Point = complex<double>;
using Cubic = array<Point, 4>;
using Chain = vector<Cubic>;
using Line = vector<Point>;
constexpr double pi = 3.14159265358979323846;
constexpr Point normal(0, 1);
inline double dot(Point a, Point b) { return real(conj(a) * b); }
inline Point unit(Point p) { return p / abs(p); }
inline double smooth(double x) {
  x = clamp(x, 0., 1.);
  return x * x * (3 - 2 * x);
}
inline double edgeDistance(Point p, Point ray) {
  auto side = [](double pos, double dir) {
    return abs(dir) < 1e-12 ? 1e10 : ((dir > 0 ? 40 : 0) - pos) / dir;
  };
  return min(side(p.real(), ray.real()), side(p.imag(), ray.imag()));
}
struct Arm {
  double bearing, width, wind;
  array<double, 16> random;
  int cursor = 0;
  Point end, tangent{};
  Chain curves;
  Line path;
  double slide = 0, length = 0, peak = 0, mean = 0, lateral = 0,
         clearance = 100;
  double draw() { return random.at(cursor++); }
  void boundary(Point m) {
    Point ray = polar(1., (bearing - 90) * pi / 180);
    double len = edgeDistance(m, ray);
    Point p = m + ray * len;
    double delta = (2 * draw() - 1) * wind * min(len / 10, 2 * width);
    if (min(abs(p.real()), abs(40 - p.real())) < 1e-8)
      end = {round(p.real()), clamp(p.imag() + delta, 0., 40.)};
    else
      end = {clamp(p.real() + delta, 0., 40.), round(p.imag())};
    slide = abs(end - p);
  }
  // Centripetal Catmull-Rom and Hermite transition at a direct turn.
  Chain radial(Point m) {
    Point t = unit(end - m), start = m;
    Chain result;
    if (abs(tangent) > 0 && abs(tangent - t) > 1e-8) {
      double d = min(abs(end - m) * .88, width * (2 + 5 * abs(tangent - t)));
      start = m + t * d;
      result.push_back(
          {m, m + tangent * (.46 * d), start - t * (.3 * d), start});
    }
    double len = abs(end - start);
    int n = max(1, int(round(len / (8 - (8 - (3.5 + .75 * width)) * wind))));
    double amp = wind * min(len / 6, 3 * width), z = 0;
    vector<double> noise(n + 1);
    for (int i = 1; i < n; i++)
      noise[i] = z = .65 * z + .35 * (2 * draw() - 1);
    noise[0] = noise[1];
    noise[n] = noise[n - 1];
    Line pts{start};
    for (int i = 1; i < n; i++) {
      double f = double(i) / n;
      double v = clamp(2.3 * (noise[i - 1] + 2 * noise[i] + noise[i + 1]) / 4,
                       -1., 1.);
      pts.push_back(start + t * (len * f) +
                    normal * t * (amp * 16 * f * f * (1 - f) * (1 - f) * v));
    }
    pts.push_back(end);
    vector<double> dt;
    for (int i = 0; i < n; i++)
      dt.push_back(sqrt(abs(pts[i + 1] - pts[i])));
    Line slopes{t * dt.front()};
    for (int i = 1; i < n; i++) {
      double u = dt[i - 1], v = dt[i];
      slopes.push_back(
          ((pts[i] - pts[i - 1]) * (v / u) + (pts[i + 1] - pts[i]) * (u / v)) /
          (u + v));
    }
    slopes.push_back(t * dt.back());
    for (int i = 0; i < n; i++)
      result.push_back({pts[i], pts[i] + slopes[i] * (dt[i] / 3),
                        pts[i + 1] - slopes[i + 1] * (dt[i] / 3), pts[i + 1]});
    return result;
  }
  Chain excursion(Point m, int fan) {
    Point t = unit(end - m);
    double len = abs(end - m);
    Line pts{m};
    if (fan) {
      double along = 9.7 + .55 * draw(), offset = 4.1 + .7 * draw();
      pts.push_back(m + t * along + normal * t * (fan * offset));
    } else {
      double sign = draw() < .5 ? -1 : 1;
      bool twice = len / width >= 9.7 && draw() < .8;
      double size = len *
                    (.043 + pow(2 * wind - 1, 1.3) * (twice ? .124 : .197)) *
                    (.81 + .29 * draw());
      Point s = t * normal * (sign * size);
      pts.push_back(
          m +
          t * (len * ((twice ? .265 : .46) + (twice ? .04 : .08) * draw())) +
          s);
      if (twice) {
        double f = .695 + .04 * draw(), g = .71 + .38 * draw();
        pts.push_back(m + t * (len * f) - s * g);
      }
    }
    pts.push_back(end);
    Chain result;
    for (size_t i = 1; i < pts.size(); i++) {
      Point a = pts[i - 1], b = pts[i];
      double h = dot(b - a, t) * .405;
      result.push_back({a, a + (i == 1 && abs(tangent) > 0 ? tangent : t) * h,
                        b - t * h, b});
    }
    return result;
  }
  // Match derivative magnitudes before blending profiles with different knots.
  static vector<double> timeline(const Chain &line) {
    vector<double> times{0};
    double step = 1;
    for (size_t i = 0; i < line.size(); i++) {
      if (i)
        step *=
            abs(line[i][1] - line[i][0]) / abs(line[i - 1][3] - line[i - 1][2]);
      times.push_back(times.back() + step);
    }
    double total = times.back();
    for (double &v : times)
      v /= total;
    return times;
  }
  static Chain partition(Chain line, const vector<double> &times,
                         const vector<double> &knots) {
    Chain parts;
    size_t i = 0;
    for (size_t j = 1; j < knots.size(); j++) {
      if (abs(knots[j] - times[i + 1]) < 1e-9) {
        parts.push_back(line[i++]);
        continue;
      }
      double f = (knots[j] - knots[j - 1]) / (times[i + 1] - knots[j - 1]);
      auto mix = [f](Point a, Point b) { return a + (b - a) * f; };
      auto [a, b, c, d] = line[i];
      Point u = mix(a, b), v = mix(b, c), z = mix(c, d), p = mix(u, v),
            q = mix(v, z), r = mix(p, q);
      parts.push_back({a, u, p, r});
      line[i] = {r, q, z, d};
    }
    return parts;
  }
  void shape(Point m, int fan) {
    if (wind <= .75 ||
        (abs(tangent) > 0 && abs(tangent - unit(end - m)) >= .42)) {
      curves = radial(m);
      return;
    }
    int before = cursor;
    curves = excursion(m, fan);
    if (wind >= 1)
      return;
    int after = cursor;
    cursor = before;
    Chain old = radial(m);
    if (!fan)
      cursor = after;
    auto a = timeline(old), b = timeline(curves), knots = a;
    knots.insert(knots.end(), b.begin(), b.end());
    sort(knots.begin(), knots.end());
    knots.erase(unique(knots.begin(), knots.end(),
                       [](double x, double y) { return y - x < 1e-9; }),
                knots.end());
    old = partition(old, a, knots);
    curves = partition(curves, b, knots);
    double f = smooth((wind - .75) * 4);
    for (size_t i = 0; i < curves.size(); i++)
      for (int j = 0; j < 4; j++)
        curves[i][j] = old[i][j] + (curves[i][j] - old[i][j]) * f;
  }
  bool sample(Point m) {
    path.push_back(m);
    bool inside = true;
    for (auto [p, q, r, s] : curves) {
      Point a = s - p + 3. * (q - r), b = 3. * (r - 2. * q + p),
            c = 3. * (q - p);
      double speed = 3 * max({abs(q - p), abs(r - q), abs(s - r)});
      // Bound chord error by the second derivative divided by 8 n^2.
      int n =
          max({4, int(ceil(speed / .1)),
               int(ceil(sqrt(max(abs(2. * b), abs(6. * a + 2. * b)) / .08)))});
      for (int i = 0; i <= n; i++) {
        double u = double(i) / n;
        Point v = (3. * a * u + 2. * b) * u + c;
        double k =
            abs(imag(conj(v) * (6. * a * u + 2. * b))) / pow(norm(v), 1.5);
        peak = max(peak, k);
        if (!i)
          continue;
        Point pt = i == n ? s : ((a * u + b) * u + c) * u + p;
        if (max(abs(pt.real() - 20), abs(pt.imag() - 20)) > 20.00000001)
          inside = false;
        double dl = abs(pt - path.back());
        length += dl;
        mean += dl * k;
        lateral = max(lateral, abs(dot(pt - m, normal * unit(end - m))));
        path.push_back(pt);
      }
    }
    mean /= length;
    return inside;
  }
};
inline double separation(const Line &path, double width) {
  vector<double> arc{0};
  for (size_t i = 1; i < path.size(); i++)
    arc.push_back(arc.back() + abs(path[i] - path[i - 1]));
  double best = 100;
  size_t j = 1;
  for (size_t i = 0; i < path.size(); i++) {
    while (j < path.size() && arc[j] - arc[i] < 2 * width)
      j++;
    for (size_t k = j; k < path.size();) {
      double d = abs(path[k] - path[i]);
      best = min(d, best);
      k += 1 + size_t((d - best) / .1000001);
    }
  }
  return best;
}
inline bool crossing(const Line &a, const Line &b) {
  auto side = [](Point p, Point q, Point r) {
    return imag(conj(q - p) * (r - p));
  };
  for (size_t i = 1; i < a.size(); i++)
    for (size_t j = 1; j < b.size(); j++) {
      if (i == 1 && j == 1)
        continue;
      Point p = a[i - 1], q = a[i], r = b[j - 1], s = b[j];
      if (max(min(p.real(), q.real()), min(r.real(), s.real())) >
          min(max(p.real(), q.real()), max(r.real(), s.real())))
        continue;
      if (max(min(p.imag(), q.imag()), min(r.imag(), s.imag())) >
          min(max(p.imag(), q.imag()), max(r.imag(), s.imag())))
        continue;
      if (side(p, q, r) * side(p, q, s) <= 0 &&
          side(r, s, p) * side(r, s, q) <= 0)
        return true;
    }
  return false;
}
} // namespace woodland
