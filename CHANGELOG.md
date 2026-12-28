# Changelog

All notable changes to FoundryMap will be documented in this file.

The project follows [Semantic Versioning](https://semver.org/) once public
releases begin.

## 0.2.1 (Unreleased)

- Support Ruby 4.1 by registering the woodland extension's C++ callbacks
  directly, avoiding deprecated `ANYARGS` casts. The Ruby API is unchanged.

## 0.2.0 (2026-12-27)

- Generate a 40 × 40 square woodland encounter from the command line or
  Ruby. Export a WebP background, a Foundry VTT v12 Scene with walls and
  an optional overlay for difficult terrain. The first example creates
  a Scene named `Woodland Junction`.
- Follow the README to install the two gems, generate a map and import it
  into Foundry. The CLI lists missing options and marks required flags
  in `foundry-map mixed-woodland --help`.
- Use the optional `foundry_map-mixed_woodland` companion for woodland art
  and example configurations. Core also accepts compatible local packs.
  The new generator and pack interfaces are experimental.

### For Ruby developers

- Keep opaque images visible when rotating them with `Graphic#rotate` or
  `Graphic#rotate!`. Images with an alpha channel retain their transparency.
- Add `FoundryMap::MixedWoodland.validate(biome:, config: nil)` for checking
  local packs and returning their identity without generating a map.
  Accept the public `foundry-map/woodland-biome@1` and `mixed-woodland@1`
  pair alongside the exact trial pair. Report incompatible pairs with
  the core version and supported alternatives.
- Use the optional 0.2.0 companion's `FoundryMap::Packs::MixedWoodland`
  for installed manifest and example paths. Core remains independent of it.
- Building the native woodland extension requires a C++17 toolchain.
- Read only the overlapping region when evaluating and composing raster masks.
- Update the development bundle to RDoc 8.2.0 and SimpleCov 1.3.3.
- Preserve masked Difference compositing on ImageMagick 7.1.2-35 by making the
  compatibility layer's intermediate source explicitly opaque. Exercise that
  release alongside 7.1.2-27 and 7.1.2-28 in CI.
- Set pixel alpha explicitly in compatibility probes and spec setup to support
  RMagick 7.2's corrected positional opacity argument.
- Require Ruby 3.3 or newer and exercise Ruby 3.3, 3.4, and 4.0 in CI.
- Adopt the shared `ncs_rubocop_conf` v0.2.1 RuboCop policy, including its Rake
  and RSpec profiles and exception audit.
