# Repository guidance

## Project direction

Read `docs/agent/vision.md` before making architectural or product-level changes. It
defines the intended scope, priorities, and open design questions for this gem.

FoundryMap is an experimental Ruby toolkit for generating attractive, playable
battlemaps and exporting them to Foundry VTT. The first archetypal use case is a
forest path map that is ready to import and play.

## Design guardrails

- Treat composability as the primary architectural requirement. Components
  should be usable at multiple levels of abstraction and different grammar
  approaches should be able to interoperate.
- Keep low-level geometry, graphics, layout, and map-domain models independent
  of Foundry wherever practical. Foundry-specific schemas belong at integration
  and export boundaries.
- Preserve deterministic generation: the same seed, configuration, and input
  assets must produce the same result. Do not introduce ambient randomness,
  time-dependent behavior, or unstable ordering into generation paths.
- Prefer useful output with clear warnings when constraints cannot all be
  satisfied. Do not silently hide degradation, but avoid making recoverable
  generation problems fatal.
- Design generated output for actual play. Valid walls, lights, elevation, and
  export data matter more than an elegant intermediate result that cannot be
  used in Foundry.
- Do not prematurely standardize on a grammar representation or custom DSL.
  Major grammar abstractions require design discussion and comparison with
  established generative systems first.
- APIs and pack formats may change freely during this exploratory phase. Once
  multiple real data packs exist, add explicit conversion paths between format
  versions instead of preserving every historical representation in the core.
- Track current Foundry VTT and Levels module behavior during early development.
  Isolate version-specific details so they do not leak into generic models.
- Dependencies need not be minimal, but they must be open source, usable from
  Ruby, and available on macOS.

## How to work

- Discuss architecture before implementing major abstractions, especially map
  grammars, pack formats, generation orchestration, or Foundry integration.
- Work in small, test-driven increments. Add or update specs with every behavior
  change and include unhappy paths, warnings, and deterministic behavior where
  relevant.
- Avoid speculative framework code. Prefer the smallest abstraction exercised
  by a real generator or data pack, beginning with the forest path milestone.
- Keep data-pack authoring approachable and iteration-friendly. Avoid requiring
  Ruby code where declarative data can express a concept clearly, while not
  forcing complex behavior into an awkward data format.
- Update user-facing or design documentation when changing public behavior,
  formats, constraints, or architectural decisions.

## Verification

Install dependencies with:

```sh
bundle install
```

Run the complete repository checks with:

```sh
bundle exec rake
```

Run individual checks when iterating with:

```sh
bundle exec rspec
bundle exec rubocop
```

RSpec is the test framework and SimpleCov measures coverage. Aim for 100% test
coverage; new uncovered behavior should be treated as unfinished unless there
is a documented reason it cannot be exercised meaningfully.

Use RuboCop and keep it current. Strongly prefer correcting source code over
disabling cops, excluding files, or adding inline exceptions. Discuss any
proposed `.rubocop.yml` change with the maintainer before making it.

