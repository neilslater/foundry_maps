# FoundryMap

Generate a battlemap and import it into **Foundry VTT v12** with the walls
already in place. Start with **Woodland Junction**, a fork in a forest
trail on a 40 × 40 grid. Each square is five feet across.

<img src="https://raw.githubusercontent.com/neilslater/foundry_maps/4b15ba1e26b5862247360a8208cbc178272b2e7b/docs/images/junction.webp" width="500" alt="Overhead map of three muddy trails meeting between oak trees, rocks and patches of undergrowth">

*Woodland Junction, seed 1. This is the background you'll generate below.
Foundry adds the grid, walls and optional terrain markers.*

`foundry_map` provides the command-line tool and [Ruby library](#ruby-primitives).
The [Mixed woodland pack](https://github.com/neilslater/foundry_map-mixed_woodland)
provides the artwork, wall shapes and three example configurations.
You can use the library on its own or supply your own compatible pack.
The interfaces are experimental. [Start with installation](#installation).

## Installation

You need **Ruby 3.3 or later**, Bundler, Git, a C++17 compiler, Make,
`pkg-config` and ImageMagick 7 with PNG and WebP support. You can make
and view the map on your computer without running Foundry.

On macOS, install the Xcode Command Line Tools with `xcode-select --install`
if needed. With [Homebrew](https://brew.sh/) available, run the following
in Terminal. Check that `ruby -v` reports at least 3.3.

```sh
brew install imagemagick pkg-config
ruby -v
bundle -v
```

If `bundle` is missing, run `gem install bundler` with that Ruby active.

To try the upcoming 0.2.1 release with the 0.2.0 woodland pack, run this
block once in a directory where you keep your projects. It creates
`woodland-demo`, writes a Gemfile and installs both gems from GitHub.
No repository checkout is needed.

```sh
mkdir woodland-demo && cd woodland-demo && cat > Gemfile <<'RUBY'
source "https://rubygems.org"

gem "foundry_map", github: "neilslater/foundry_maps",
                   ref: "72b7871adca49ddf57ac03b7499ac84b736a9a93"
gem "foundry_map-mixed_woodland", github: "neilslater/foundry_map-mixed_woodland",
                                  ref: "1e22f98238aad4918257e02ad2303f827c28d114"
RUBY
bundle install
```

Keep `Gemfile.lock` so you can install the same versions again.

## Generate your first map

In `woodland-demo`, run this block in Terminal. The first line finds the
installed pack. The **configuration** sets the seed and paths through the
woods. The **biome** lists the artwork and rules for placing it.

```sh
pack=$(bundle info foundry_map-mixed_woodland --path)

mkdir -p out
bundle exec foundry-map mixed-woodland \
  --config "$pack/examples/junction.json" \
  --biome "$pack/assets/mixed-woodland/biome.json" \
  --image out/woodland.webp --background-src woodland/woodland.webp \
  --difficulty-image out/difficulty.webp --difficulty-src woodland/difficulty.webp \
  --scene out/scene.json --metadata out/generation.json
```

You should have four files in `out/`. The background is 4000 × 4000 pixels.
`--image` and `--difficulty-image` set the local output filenames.
The `--background-src` and `--difficulty-src` values tell Foundry where
to find those images after you copy them.

## Import into Foundry VTT v12

Open `out/woodland.webp` to see the map. The grid and walls appear in
Foundry. A separate tile shows white **D** markers on difficult ground.

| File in `out/` | What to do with it |
| --- | --- |
| `woodland.webp` | Copy the background to `Data/woodland/woodland.webp`. |
| `difficulty.webp` | Copy the transparent overlay to `Data/woodland/difficulty.webp`. |
| `scene.json` | Import this file into a new blank Scene. |
| `generation.json` | Keep this record of the seed, settings and placements for replay. |

1. In your Foundry user data directory, create `Data/woodland/` and
   copy both images there. The Scene uses paths relative to `Data`, so
   match the filenames and capitalisation.
2. **Import replaces the selected Scene's data.** Create a new blank Scene,
   right-click it in the Scenes directory, choose **Import Data** and
   select `out/scene.json`.
3. Open **Woodland Junction**. Check the grid and walls, then try hiding
   the difficulty tile. The markers are a visual aid. The GM still applies
   movement costs.

## Make another map

Try a bend in a trail without the white markers. This example writes to
`bend/` so your first map stays intact. It uses the unmarked biome and
omits both difficulty options. The terrain grid is still in the metadata.

```sh
pack=$(bundle info foundry_map-mixed_woodland --path)

mkdir -p bend
bundle exec foundry-map mixed-woodland \
  --config "$pack/examples/bend.json" \
  --biome "$pack/assets/mixed-woodland/unmarked.json" \
  --image bend/woodland.webp --background-src bend/woodland.webp \
  --scene bend/scene.json --metadata bend/generation.json
```

- For unbroken woodland, use `forest.json` in place of `bend.json`.
- For a different junction, copy the [configuration](examples/mixed-woodland.json)
  with `cp "$pack/examples/junction.json" my-woods.json`. Change `"seed": 1`
  to `"seed": 17` in the copy, then pass `--config my-woods.json`.
- Give each map its own output and Foundry media folders. Existing output
  files are protected unless you explicitly pass `--overwrite`.

For a list of flags run `bundle exec foundry-map mixed-woodland --help`.
The [woodland guide](examples/mixed-woodland.md) covers the
[Ruby generator](examples/mixed-woodland.md#using-the-installed-gems),
[troubleshooting](examples/mixed-woodland.md#troubleshooting),
[custom encounters](examples/mixed-woodland.md#changing-the-encounter)
and [sharing maps](examples/mixed-woodland.md#sharing-a-map).

## Ruby primitives

For a project that only needs map geometry or graphics, keep the `source`
and `foundry_map` entries in the Gemfile and omit the companion. Run
`bundle install`. This example builds a map with a single wall.

```ruby
require "foundry_map"

start = FoundryMap::Vector.new(100, 200)
finish = start + [300, 0]
wall = FoundryMap::WallSegment.standard(c: [start.x, start.y, finish.x, finish.y])
map = FoundryMap::Map.new(walls: [wall])
```

`FoundryMap::Graphic` wraps `Magick::Image` for loading, saving, masking,
compositing and rotation. `FoundryMap::Map` and `FoundryMap::Feature` check
their layers when constructed.

## Versions

Once 0.2.1 is available on RubyGems, keep the `source` line and replace
the two GitHub entries with `gem "foundry_map", "0.2.1"` and
`gem "foundry_map-mixed_woodland", "0.2.0"`. Run `bundle install` again.

## Development

CI checks the woodland extension for C++ warnings and runs the specs on
Linux with Ruby 3.3, 3.4, 4.0 and 4.1, and on macOS with Ruby 4.1 and
Homebrew ImageMagick. The quality suite runs on Linux with Ruby 4.0.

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

The Linux quality job also runs ShellCheck on the standalone scripts and
actionlint on all GitHub Actions workflows, including their inline shell
commands. With both tools on your PATH, run these checks from the repository
root.

```sh
shellcheck bin/setup .github/check-native
actionlint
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
