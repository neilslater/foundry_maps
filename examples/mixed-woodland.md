# Mixed woodland

A run covers 200 × 200 feet at 100 pixels per five-foot square. It writes
a gridless 4000 × 4000 quality-80 WebP and a Foundry v12 Scene. With marker
art it also writes a transparent lossless WebP. The Scene places this tile
at 40% opacity and uses a 3 px black grid at 30%. Token vision, exploration
and global light are enabled. The Level and Wall Height settings and the
tile module flags come from the v12 play test. Generation needs no Foundry
connection.

## Using the installed gems

Follow [Installation](../README.md#installation) first. Save this as
`junction.rb` alongside your Gemfile, then run `bundle exec ruby junction.rb`.
Use a fresh directory if you've already made a map in `out/`.

```ruby
require 'foundry_map'
require 'foundry_map-mixed_woodland'
require 'fileutils'

FileUtils.mkdir_p('out')
pack = FoundryMap::Packs::MixedWoodland
inputs = { config: pack.example('junction'), biome: pack.manifest }
generator = FoundryMap::MixedWoodland.new(**inputs)
result = generator.generate(
  image: 'out/woodland.webp', background_src: 'woodland/woodland.webp',
  difficulty_image: 'out/difficulty.webp', difficulty_src: 'woodland/difficulty.webp',
  scene: 'out/scene.json', metadata: 'out/generation.json'
)
puts result[:counts]
```

The companion offers `forest`, `bend` and `junction` configurations. For
a marker-free Scene use `pack.manifest(markers: false)` or pass the
companion's `unmarked.json` on the command line. Omit both difficulty
arguments. The placement, background, walls and terrain grid are unchanged.
Foundry media sources must be distinct nonblank paths or URLs. Copy the
images to the stated locations before importing into a new blank Scene.

### Troubleshooting

| Symptom | What to check |
| --- | --- |
| Bundler cannot find RMagick | Include `source "https://rubygems.org"` in the Gemfile. Check `ruby -v` and run `bundle install` again. |
| A native extension fails to build | On macOS, check `xcrun --find clang++`, `make -v`, `pkg-config --modversion MagickCore` and `magick -version`. ImageMagick 7 needs PNG and WebP support. |
| Missing command or option | In the directory with the Gemfile, run `bundle exec foundry-map mixed-woodland --help`. |
| The output file already exists | Choose new output paths and create their parent directory. Only use `--overwrite` if you want to replace the previous files. |
| Generation asks for difficulty arguments | Supply both the overlay file and its Foundry source for the marked pack. Omit both for the unmarked pack. |
| The Scene is blank or the overlay is missing | Match the paths and case of `background.src` and `tiles[0].texture.src` in the Scene to the files under Foundry's Data folder. Check tile visibility. |

### Validation and compatibility

To check a pack without writing a map, call
`FoundryMap::MixedWoodland.validate(**inputs)` with the paths above.
The method `FoundryMap::MixedWoodland.validate(biome:, config: nil)` checks a local
manifest, all its resources (including unselected variants) and optionally
a map configuration. It returns the same string-keyed hash as
`result[:biome]` with `id`, `revision`, `algorithm`, canonical `sha256` and a
`resources` map of relative paths to SHA-256 digests. Invalid files raise
`ArgumentError`. Check the named path, restore matching assets or choose a
compatible pack and core. Validation writes nothing and cannot predict
placement or image encoding. Generation repeats these checks, so skip the
separate validation call if you only need a map.

The 0.2.0 companion requires core 0.2.0 or later. Future core versions may
change these experimental interfaces. Pin a tested pair and keep the
lockfile. For replay record both gem versions, the biome digest, the seed
and configuration, and the rendering stack.

If upgrading from the trial, move `.example` and `.manifest` to
`FoundryMap::Packs::MixedWoodland`. Continue to create the generator with
`FoundryMap::MixedWoodland.new`. To test local builds with the native
prerequisites and core dependencies installed, run `gem install --local`
with the paths to both gem files, core first.

### Sharing a map

The companion's PNGs are CC0. Its artwork requires no credit when sharing
rendered WebPs. Check the terms of any other assets you add. Companion
JSON is MIT-licensed. Include its copyright and permission notice when
redistributing copies or substantial portions. Scenes use transformed
wall data and optional generation metadata includes the normalised config.
We recommend including the companion's [licence notice](https://github.com/neilslater/foundry_map-mixed_woodland/blob/main/LICENSE.txt)
when sharing Scenes with pack walls or metadata based on its examples.

## Changing the encounter

Copy [the example](mixed-woodland.json). Keep the format and map fields
as given. Choose a nonblank scene name and an integer seed from 0 through
2⁶³ − 1. Supply up to six branches. An empty list creates unbroken woodland.

| Branch field | Meaning |
| --- | --- |
| `id` | Unique stable name starting with a lowercase letter or digit, followed by lowercase letters, digits, dots, underscores or hyphens |
| `bearing_degrees` | −360 to 360 clockwise from north, measured from the meeting point toward the edge. Keep at least 20° between bearings, including across north. |
| `width_squares` | 1 to 3 squares, including fractional widths |
| `windiness` | 0 to 100. Zero removes random bends and edge slide. |

Two approaches with matching width and windiness form one continuous
turn, even at zero. Other junctions widen around the meeting. The generator
checks the curves, the reserved corridor, entrance separation, connectivity
and enclosed pockets before placing objects. After 20 failed layouts it
reports the reasons and stops. For a crowded fan try greater bearing
separation or lower windiness.

A placement counts once by its anchor. Art, masks and walls may cross map
edges. Gameplay uses authored ground and foliage masks, wall rings and a
separate difficulty field. Impassable rings are shaded walnut at 55%.
A square is difficult when its mean coverage exceeds 50%. Canopies can
overhang a path. The reserved route excludes ground claims, blocking walls
and grass. Counts can fall short when all five positions for a request fail.

## Preparing a biome

Start with a copy of the companion's `assets/mixed-woodland` directory.
Core 0.2.0 accepts these exact pairs. Keep trial files intact for replay.

| Pack | `format` | `algorithm` |
| --- | --- | --- |
| Public | `foundry-map/woodland-biome@1` | `mixed-woodland@1` |
| Legacy trial | `local/forest-study@2` | `forest-path-study-2` |

Use the directory name as the biome ID. Update revisions and credits
when changing assets. Each image or wall reference gives a relative `path`
and lowercase `sha256` of the file bytes. For example, run
`shasum -a 256 image.png`. Keep files inside the pack with no symlinks or
parent traversal. References, including unused variants, are checked before
generation. The core never discovers or downloads assets.

* Supply seamless 2400 × 2400 sRGB ground and path PNGs. The reference blends
  20% path texture with worn ground darkened by nine levels. Grass coverage
  ranges from 0 to 1 and defaults to zero. An optional 100 × 100 transparent
  sRGB marker is drawn once at its authored opacity per difficult cell.
* Prepare transparent sRGB art at 100 px per square with canvas dimensions
  divisible by ten. Give each variant a globally unique ID, revision,
  provenance, physical width and ground claim. Use the centre or an explicit
  pixel anchor shared by all its layers. A cluster rotates as one object.
* Align opaque greyscale PNGs to the same extent. Use 20 samples per square
  for placement, 10 for difficulty and 100 for an optional shadow source.
  White indicates full coverage. Shadows fall back to artwork alpha.
  Missing difficulty and walls mean no contribution. A wall file contains
  one ordered, closed ring of local v12 segments without document IDs.
* Declare types in placement order. Each type requests its per-100-square
  density times 16, rounded to the nearest integer. Put all shade producers
  before types with a nonzero light preference. Use −1 for shade, +1 for
  open sky and 0 for neutral. Each placement layer conflicts with itself
  at 50% opacity. Rendering follows the separate layer order, drawing earlier
  placements on top within a layer.
* Keep nonblank provenance for each file-backed material and each variant,
  including its supporting files. Artwork rights are separate from the
  core code licence.

## Diagnostics and replay

Pass `--metadata` to retain normalized input, pack digest and checksums,
graphics and encoder information, layout attempts, counts, rejections,
accepted transforms, wall count and the 40 × 40 difficulty grid. Use
`--debug-dir` for a unique subdirectory of path masks. An `incomplete`
file identifies interrupted diagnostics. Inject a Ruby Logger via `logger:`
for DEBUG rejection details. The default console reports INFO and warnings.

Repeat the same input on the same Ruby, ImageMagick and encoder stack.
Branch array order and the pack's absolute location do not steer generation.
Keep branch IDs and authored type and variant order stable. Compare decoded
pixels and placements. Scene document IDs are fresh per export. Debug paths
are specific to an invocation.

Output parents must exist. Use `--overwrite` to allow replacement across
the requested set. Exclusive sibling locks protect each output. Media and
JSON are staged and decoded before publication. Replacements use per-file
renames, with the Scene last. Ordinary errors roll back the set. A failed
generation or completed rollback can still publish requested failure
metadata. Preflight or lock errors leave the destinations alone.

A crash can leave a mixed set. Check the PID and destinations in each
`.lock` file. Ensure the writer has stopped, inspect adjacent
`.woodland-*` files and restore originals from the reported `.backup`
links before removing stale locks. If recovery is uncertain, generate a
fresh set under different names.
