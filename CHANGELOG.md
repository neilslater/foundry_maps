# Changelog

All notable changes to FoundryMap will be documented in this file.

The project follows [Semantic Versioning](https://semver.org/) once public
releases begin.

## 0.2.0 (unreleased)

- Add `FoundryMap::MixedWoodland.validate(biome:, config: nil)` for checking
  local packs and returning their identity without generating a map.
  Accept the public `foundry-map/woodland-biome@1` and `mixed-woodland@1`
  pair alongside the exact trial pair. Report incompatible pairs with
  the core version and supported alternatives.
- Use the optional 0.2.0 companion's `FoundryMap::Packs::MixedWoodland`
  for installed manifest and example paths. Core remains independent of it.
- Add the experimental `mixed-woodland` command and `FoundryMap::MixedWoodland`
  generator with deterministic paths, layered placement, WebP rendering,
  difficulty markers and Foundry v12 export. Supply local artwork separately.
  Building the gem now requires a C++17 toolchain.
- Read only the overlapping region when evaluating and composing raster masks.
- Update the development bundle to RDoc 8.2.0 and SimpleCov 1.3.3.

- Preserve masked Difference compositing on ImageMagick 7.1.2-35 by making the
  compatibility layer's intermediate source explicitly opaque. Exercise that
  release alongside 7.1.2-27 and 7.1.2-28 in CI.
- Set pixel alpha explicitly in compatibility probes and spec setup to support
  RMagick 7.2's corrected positional opacity argument.
- Require Ruby 3.3 or newer and exercise Ruby 3.3, 3.4, and 4.0 in CI.
- Adopt the shared `ncs_rubocop_conf` v0.2.0 RuboCop policy, including its Rake
  and RSpec profiles and exception audit.
