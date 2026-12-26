# FoundryMap

FoundryMap is an experimental Ruby toolkit for generating attractive,
deterministic battlemaps and preparing them for Foundry VTT. Its first proving
ground is a ready-to-play forest path encounter map.

The `mixed-woodland` generator creates forest encounters from a seed, a list of
approaches and a local biome manifest. The Ruby toolkit also provides reusable
map, feature, wall, vector and RMagick graphics primitives. Both interfaces
are experimental.

## Requirements

- Ruby 3.3 or newer
- ImageMagick 7 with PNG and WebP support and `pkg-config`
- A C++17 compiler and make for the native extension (Xcode Command Line Tools on macOS)

On macOS:

```sh
brew install imagemagick pkg-config
```

## Installation

FoundryMap has not yet been released to RubyGems. To use the current repository
version from Bundler:

```ruby
gem "foundry_map", github: "neilslater/foundry_maps"
```

## Generate a mixed woodland

With the core repository and the local `foundry_map-mixed_woodland` companion
in sibling directories, run the following from the core checkout.

```sh
bundle install
bundle exec rake compile
mkdir -p out
bundle exec exe/foundry-map mixed-woodland \
  --config examples/mixed-woodland.json \
  --biome ../foundry_map-mixed_woodland/assets/temperate-forest-trial/biome.json \
  --image out/woodland.webp --background-src woodland/woodland.webp \
  --difficulty-image out/difficulty.webp --difficulty-src woodland/difficulty.webp \
  --scene out/scene.json --metadata out/generation.json
```

Copy both WebPs into `woodland/` in Foundry's data directory. For hosted
media use the two complete URLs as the source arguments. In Foundry v12,
create a **new blank Scene** and use **Import Data** with `out/scene.json`.
Import replaces the selected Scene's data. Check the grid and walls, then
try the difficulty tile visible and hidden. It is a visual aid, so the GM
still adjudicates terrain costs.

The core gem includes the [example configuration](examples/mixed-woodland.json).
The artwork and biome manifests live in the companion. See the
[woodland guide](examples/mixed-woodland.md) for Ruby use, pack preparation,
custom paths, replay and failure recovery.

## Ruby primitives

```ruby
require "foundry_map"

start = FoundryMap::Vector.new(100, 200)
finish = start + [300, 0]

wall = FoundryMap::WallSegment.standard(
  c: [start.x, start.y, finish.x, finish.y]
)

map = FoundryMap::Map.new(walls: [wall])
```

`FoundryMap::Graphic` wraps `Magick::Image` and supports loading, saving,
masking, compositing, and rotation. `FoundryMap::Map` and
`FoundryMap::Feature` validate their graphical, category, exclusion, and wall
layers when constructed.

## Development

Install dependencies and run the complete quality suite:

```sh
bin/setup
bundle exec rake
```

The default Rake task runs specs with enforced line and branch coverage,
RuboCop and its exception audit, Bundler Audit, YARD documentation checks, and
gem package validation. Individual checks remain available:

```sh
bundle exec rake spec
bundle exec rubocop
bundle exec ncs-rubocop-conf-audit
bundle exec bundle-audit check --update
bundle exec rake yard_check
bundle exec rake package_check
```

### RuboCop policy

The repository inherits the base, Rake, and RSpec profiles from the immutable
`ncs_rubocop_conf` v0.2.0 tag. Refactor offenses by default while preserving
public behavior, meaningful assertions, and coverage. Before adding, retaining,
widening, or disabling an exception, consult the maintainer with the exact
offense, affected code, alternatives, constraint, proposed scope, and tradeoff.
Every approved exception must have an immediately preceding
`# RuboCop rationale:` comment.

Before handoff, run both `bundle exec ncs-rubocop-conf-audit` and
`bundle exec rubocop --ignore-disable-comments`, then report every retained
local exception and rationale, including an explicit empty inventory.

Agents and contributors may prepare release commits, signed tags, and GitHub
releases. Publishing with `gem push` is intentionally left to the maintainer
because RubyGems requires MFA.

See [CHANGELOG.md](CHANGELOG.md) for notable changes. Bug reports and pull
requests are welcome at [github.com/neilslater/foundry_maps](https://github.com/neilslater/foundry_maps).

## License

FoundryMap is available under the [MIT License](LICENSE.txt).
