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

The 0.2.0 pair is in preparation. For a source install before publication,
use both development branches in your Gemfile and run `bundle install`.
Omit the second line if you supply your own pack or use only core primitives.

```ruby
gem "foundry_map", github: "neilslater/foundry_maps", branch: "woodland-companion-releases"
gem "foundry_map-mixed_woodland", github: "neilslater/foundry_map-mixed_woodland", branch: "woodland-companion-releases"
```

Once both gems are published, use `gem "foundry_map", "0.2.0"` and
`gem "foundry_map-mixed_woodland", "0.2.0"` from RubyGems for this pair.
Commit your application's lockfile for repeatable installs.

## Generate a mixed woodland

Ask the installed companion for both paths. The CLI also accepts paths
to your own compatible JSON files.

```sh
mkdir -p out
config=$(bundle exec ruby -rfoundry_map-mixed_woodland -e 'puts FoundryMap::Packs::MixedWoodland.example')
biome=$(bundle exec ruby -rfoundry_map-mixed_woodland -e 'puts FoundryMap::Packs::MixedWoodland.manifest')
bundle exec foundry-map mixed-woodland \
  --config "$config" --biome "$biome" \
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
[woodland guide](examples/mixed-woodland.md) for validation, migration from
the trial helpers, pack preparation, sharing a map and replay.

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

The default Rake task checks C++ warnings, rebuilds in release mode, then
runs specs with enforced Ruby line and branch coverage,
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

### Woodland C++ checks

`bundle exec rake c:lint` compiles the C++17 extension with warnings as
errors on macOS and Linux. Each build replaces the checkout binary. After a
special build, run `bundle exec rake c:release` to rebuild and verify a fresh
load, or `bundle exec rake spec` to rebuild and run the suite. Direct RSpec
uses the existing binary. Run one build at a time per checkout.

On Linux with a GNU g++ Ruby, `bundle exec rake c:coverage` runs the full
suite with gcov and writes gcovr reports to `coverage/cpp/`.
`bundle exec rake c:sanitize` runs it with AddressSanitizer and fatal
UndefinedBehaviorSanitizer. The unsanitized Ruby host makes leak reports
unreliable, so this run disables leak detection and SimpleCov.

To reproduce CI with Docker, run the following from the repository root.
Use `lint` or `sanitize` in place of `coverage` for the other jobs.

```sh
docker build -f .github/docker/imagemagick-compatibility.Dockerfile \
  --build-arg IMAGEMAGICK_VERSION=7.1.2-35 --build-arg NATIVE_QUALITY=true \
  -t foundry-map-native .
docker run --rm -v "$PWD/coverage:/workspace/coverage" foundry-map-native \
  sh .github/check-native coverage
```

Review missed lines and branches in `coverage/cpp/index.html`. Native
coverage requires a complete report for the binding and all three headers.
There is no minimum native percentage.

### RuboCop policy

The repository inherits the base, Rake, RSpec and native extension profiles
from the immutable `ncs_rubocop_conf` v0.2.1 tag. Refactor offenses by default while preserving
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
