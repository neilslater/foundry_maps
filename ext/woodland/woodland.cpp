#include "fields.hpp"
#include "grass.hpp"
// Include before ruby.h so Ruby 3.3 skips <cstdbool>, deprecated by GCC 15.
#include <stdbool.h>
#include <ruby.h>
namespace {
using namespace woodland;
const byte_t *buffer(VALUE value, int bytes) {
  Check_Type(value, T_STRING);
  if (RSTRING_LEN(value) != bytes)
    rb_raise(rb_eArgError, "incorrect raster size");
  return reinterpret_cast<const byte_t *>(RSTRING_PTR(value));
}
VALUE pixels(const Mask &data) {
  return rb_str_new(reinterpret_cast<const char *>(data.data()), data.size());
}
VALUE pair_value(Point point) {
  return rb_ary_new_from_args(2, DBL2NUM(point.real()), DBL2NUM(point.imag()));
}
VALUE report(const Arm &a) {
  VALUE chain = rb_ary_new();
  for (auto segment : a.curves) {
    VALUE row = rb_ary_new();
    for (auto v : segment)
      rb_ary_push(row, pair_value(v));
    rb_ary_push(chain, row);
  }
  return rb_ary_new_from_args(
      8, INT2NUM(a.cursor), DBL2NUM(a.length), DBL2NUM(a.peak), DBL2NUM(a.mean),
      DBL2NUM(a.slide), DBL2NUM(a.lateral), DBL2NUM(a.clearance), chain);
}
// Private API uses bounded plain arrays. Validate even direct calls before
// calculating buffer offsets. Only random samples come from the Ruby side.
double scalar(VALUE args, int index, double low, double high) {
  VALUE value = rb_ary_entry(args, index);
  if (!RB_FLOAT_TYPE_P(value) && !RB_INTEGER_TYPE_P(value))
    rb_raise(rb_eArgError, "number required");
  double x = NUM2DBL(value);
  if (!(x >= low && x <= high))
    rb_raise(rb_eArgError, "number outside range");
  return x;
}
VALUE layout(VALUE, VALUE args) {
  Check_Type(args, T_ARRAY);
  long size = RARRAY_LEN(args);
  if (size < 3 || size > 117 || (size - 3) % 19)
    rb_raise(rb_eArgError, "invalid branch data");
  double angle = scalar(args, 0, 0, 1), radius = scalar(args, 1, 0, 1),
         turn = scalar(args, 2, 0, 1);
  array<Arm, 6> input;
  int count = (size - 3) / 19;
  for (int i = 0; i < count; i++) {
    auto &a = input[i];
    int base = i * 19 + 3;
    a.bearing = scalar(args, base, 0, 360);
    if (i && a.bearing - input[i - 1].bearing < 20)
      rb_raise(rb_eArgError, "invalid bearing gap");
    a.width = scalar(args, base + 1, 1, 3);
    a.wind = scalar(args, base + 2, 0, 100) / 100;
    for (int j = 0; j < 16; j++)
      a.random[j] = scalar(args, base + 3 + j, 0, 1);
  }
  if (count > 1 && input[count - 1].bearing - input[0].bearing > 340)
    rb_raise(rb_eArgError, "invalid bearing gap");
  try {
    Layout result;
    result.arms.assign(input.begin(), input.begin() + count);
    string error;
    try {
      result.trace(angle, radius, turn);
    } catch (const runtime_error &e) {
      error = e.what();
    }
    VALUE arms = rb_ary_new(), masks = rb_ary_new();
    for (auto &arm : result.arms)
      rb_ary_push(arms, report(arm));
    if (error.empty())
      for (auto &mask : result.masks)
        rb_ary_push(masks, pixels(mask));
    return rb_ary_new_from_args(
        9, error.empty() ? Qnil : rb_str_new_cstr(error.c_str()),
        count ? pair_value(result.meeting) : Qnil, arms,
        INT2NUM(result.iterations), pixels(result.area),
        pixels(result.clearing), pixels(result.depth), pixels(result.detail),
        masks);
  } catch (const exception &e) {
    rb_raise(rb_eRuntimeError, "%s", e.what());
  }
}
VALUE grass(VALUE, VALUE seed, VALUE fields, VALUE settings) {
  Check_Type(fields, T_ARRAY);
  Check_Type(settings, T_ARRAY);
  Grass renderer{NUM2UINT(seed)};
  double pref = scalar(settings, 0, -1, 1),
         coverage = scalar(settings, 1, 0, 1);
  VALUE result = rb_str_new(nullptr, N * N * 4);
  byte_t *out = reinterpret_cast<byte_t *>(RSTRING_PTR(result));
  memset(out, 0, N * N * 4);
  try {
    renderer.render(out, buffer(rb_ary_entry(fields, 0), W * W),
                    buffer(rb_ary_entry(fields, 1), W * W),
                    buffer(rb_ary_entry(fields, 2), W * W), pref, coverage);
  } catch (const exception &e) {
    rb_raise(rb_eRuntimeError, "%s", e.what());
  }
  return result;
}
VALUE wear(VALUE, VALUE fields, VALUE settings) {
  Check_Type(fields, T_ARRAY);
  Check_Type(settings, T_ARRAY);
  double fraction = scalar(settings, 0, 0, 1),
         shift = scalar(settings, 1, -255, 255);
  constexpr int size = N * N;
  VALUE result = rb_str_new(nullptr, size * 3);
  auto out = reinterpret_cast<byte_t *>(RSTRING_PTR(result));
  auto get = [&](int i) {
    return buffer(rb_ary_entry(fields, i), i < 4 ? size * 3 : size);
  };
  auto g = get(0), medium = get(1), local = get(2), path = get(3), d = get(4),
       detail = get(5), fine = get(6), leaf = get(7), patch = get(8),
       broad = get(9);
  memcpy(out, g, size * 3);
  double mean[] = {78, 59, 40};
  for (int i = 0; i < size; i++) {
    if (!d[i])
      continue;
    double depth = d[i] - 80,
           offset = (broad[i] - 128) * .23 + (patch[i] - 128) * .23 +
                    (leaf[i] - 128) * .24 + (fine[i] - 128) * .14;
    double edge = smooth((depth + 26 + offset) / 69),
           core = smooth((depth + 32) / 100);
    double scatter = smooth((leaf[i] * .65 + patch[i] * .35 - 148) / 48);
    double intensity =
        edge * (.82 + .18 * core) * (1 - (.65 - .45 * core) * scatter) *
        (1 - .45 * (1 - core) * smooth((g[i * 3 + 1] - 78) / 45.));
    for (int c = 0; c < 3; c++) {
      int j = i * 3 + c;
      double l = medium[j] - local[j], grain = g[j] - medium[j];
      double val = local[j] * .85 + .15 * mean[c] + l * (l > 0 ? .16 : .35) +
                   grain * (grain > 0 ? .40 : .60);
      double dust = clamp(round(val) + shift, 0., 255.) * (1 - fraction) +
                    fraction * path[j];
      out[j] = round(g[j] * (1 - intensity) +
                     dust * intensity * (1 - detail[i] / 255.));
    }
  }
  return result;
}
} // namespace
extern "C" void Init_woodland_native() {
  VALUE native = rb_define_module_under(
      rb_path2class("FoundryMap::MixedWoodland"), "Native");
  rb_define_singleton_method(native, "layout", layout, 1);
  rb_define_singleton_method(native, "grass", grass, 3);
  rb_define_singleton_method(native, "wear", wear, 2);
}
