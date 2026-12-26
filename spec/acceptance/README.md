# Mixed woodland acceptance

Run from a compiled checkout with the companion's `trial-6-woodland`
revision. Its Ground 049 A path texture changes background pixels relative
to trial 5. Compare background digests only within the same pack revision
and rendering stack. The ordinary RSpec suite uses temporary synthetic
assets. These larger checks use the optional pack and write only to a fresh
review directory.

```sh
bundle exec rake compile
export MAGICK_THREAD_LIMIT=2
pack=../foundry_map-mixed_woodland/assets/temperate-forest-trial/biome.json
mkdir -p tmp
review=$(mktemp -d tmp/woodland.XXXXXX)
bundle exec ruby -Ilib spec/acceptance/paths.rb 79000 > "$review/paths.jsonl"
for i in {0..12}
do
  bundle exec ruby -Ilib spec/acceptance/maps.rb "$review/maps" "$pack" "$i"
done
```

The path harness runs 300 single approaches, 16 rotations, 15 topologies
at four seeds, 288 zero-wind turns and six sweeps over seeds 0–99 plus
25 held-out seeds per sweep. Pass a new starting seed after future tuning.
Every multi-branch case is repeated in reverse declaration order. Only T13
and its S6 sweep allow exhaustion. Review every failure. The `masks` field
contains base64-encoded zlib data. Inflate to two 800 × 800 byte planes in
corridor, clearing order. Cases T00–T12 form the review set. Inspect paths,
seams, canopy overhang, clarity of difficulty and walls at full size. Test
T05 and T12 in fresh Foundry v12 Scenes with token vision and markers on
and off. Import replaces the destination Scene.

For warmed timings, use the first review render as warm-up. Run each case
three more times in a fresh process. The harness reports monotonic elapsed
seconds for the command. macOS `time -l` reports peak resident bytes for
the process. Review the median time and largest resident size per map,
particularly near 30 seconds or 2 GB. Compare per-file digests and records
and verify valid unique IDs before excluding them from Scene comparisons.

```sh
for run in 1 2 3
do
  for i in 0 5 12
  do
    /usr/bin/time -l bundle exec ruby -Ilib spec/acceptance/maps.rb \\
      "$review/run-$run" "$pack" "$i" 2> "$review/time-$run-$i.log"
  done
done
```

Replay placements on fresh masks and compare uniform sampling with an
active list. The latter tries positions in an annulus of one to two times
the sum of canopy radii. Off-map proposals fall back to the corresponding
uniform draw. The fifth attempt is always uniform. Compare counts, rejection
reasons, elapsed time and the distribution of nearest tree distances.
The surface study takes a second seamless 2400 px sRGB floor PNG, outside
the distributed biome. It renders full-size unplanted ground with the same
seed and exposure, varying joins, floor sources and path detail.

```sh
for name in T00 T05 T09 T12
do
  for method in uniform disc
  do
    /usr/bin/time -l bundle exec ruby -Ilib spec/acceptance/placement.rb \\
      "$pack" "$method" "$review/maps/$name/config.json" "$review/$name-$method.json"
  done
done
bundle exec ruby -Ilib spec/acceptance/surfaces.rb "$pack" \\
  "$review/maps/T09/config.json" /path/to/forest-floor-01.png "$review/surfaces"
```
