# FoundryMap vision

## Purpose

Creating a polished battlemap for an online D&D game is too labor-intensive.
Even generic locations such as forest paths, caves, and city streets can take
hours to assemble, illustrate, wall, light, and prepare for play in Foundry VTT.

FoundryMap aims to replace much of that repeated work with rules-based map
generation. It will combine authored or sourced graphical assets with
composable generative grammars to produce visually consistent battlemaps that
can be imported directly into Foundry and played immediately.

The gem is being built first for the maintainer's own projects. It may later be
published and shared as an open-source project.

## Product promise

Given a seed, map configuration, and a defined set of input assets, FoundryMap
should reproducibly create an attractive, playable battlemap with the relevant
walls, lights, elevation, and Foundry metadata already in place.

The archetypal result is a roughly 40-by-40 forest encounter map containing a
path. A game master who needs a quick forest encounter should be able to
generate and use this map without spending three hours preparing one manually.

The top-level generator should aim for ready-to-import, ready-to-play output.
Manual editing remains a valid workflow for unusual combinations, such as
placing a location from a published adventure inside generated terrain. Those
one-off compositions do not need to be completely automated by the gem.

## Core principles

### Composability first

The system must support experimentation with different grammar types and with
components operating at different levels of abstraction. A map might be
described broadly as a forest, structurally as a path joining clearings, or
precisely as explicit connected regions. Each level should be capable of
producing useful output and of participating in a larger composition.

There is no required universal sequence beneath map intent. Different terrain
types may need different structural approaches, and grammars may create or
transform abstract topology, geometry, graphical elements, or nested map
components. Shared interfaces and domain concepts should let these approaches
interoperate without forcing them into a single rigid pipeline.

### Playability over procedural purity

Generated maps do not need to disguise every sign of procedural construction.
They do need to be visually attractive and work well in actual play. When a
configuration is difficult, the generator should produce the best useful result
it can and report clear warnings. Development can then improve the relevant
grammar or rules using concrete failures.

### High visual quality

The intended maps are high-quality illustrations, not merely schematic grids.
The graphical system should support seamless textures, modular tiles,
transparent overlays and objects, masks, and precomposed assets. It must also be
able to render graphical assets from abstract grammar output—for example, a
dungeon grammar may define a family of 6-by-6 tile shapes that are rendered
using available textures.

Consistent art direction comes from using compatible authored or sourced asset
packs, while generation supplies variety and reduces repetitive assembly.

### Determinism

The same seed, configuration, and input assets must produce the same map.
Reproducibility is important for debugging, iterating on grammars, sharing map
definitions, and regenerating prior output. Asset identity and pack versions
must form part of the effective inputs; changing an asset is a meaningful input
change.

### A generic core with Foundry integration

Low-level data models should avoid Foundry-specific concepts where a generic
map, geometry, graphics, or gameplay abstraction is sufficient. Foundry VTT is
the initial and only planned export target, so adapters and export models should
faithfully support its current schemas and behavior without defining the entire
core domain.

Foundry walls, lights, elevation, 2.5D features, and the Levels module are in
scope. The project will track current Foundry and Levels versions during early
development rather than promising compatibility with fixed historical versions.

## Terrain packs and grammars

A terrain pack should eventually be able to introduce a new terrain type using
graphics and generative rules. Packs may also define terrain-appropriate walls,
lighting, elevation, and other relevant Foundry metadata.

Ease of authoring and rapid iteration are important. The eventual division
between Ruby behavior, declarative data, and documentation should be chosen for
design clarity and usability rather than according to a predetermined format.

The grammar system is intentionally undecided. Before adopting a Ruby DSL,
YAML/JSON schema, custom language, or hybrid approach, the project should study
established abstract and compositional grammar systems suitable for procedural
maps. Candidate designs should be assessed against real examples, especially
the forest path milestone, and should support:

- composition across different grammar types and abstraction levels;
- deterministic evaluation from explicit inputs;
- authoring, inspection, and iteration without unnecessary friction;
- graphical generation as well as abstract layout generation;
- validation, partial success, and actionable warnings;
- pack evolution and eventual conversion between pack-format versions.

APIs and data formats may change freely while these ideas are explored. After
several useful terrain packs establish the real requirements, the project should
version pack formats and provide conversion tools between versions.

## Priorities

When goals compete, use this order:

1. Composability across grammar types, components, and abstraction levels.
2. Playability and correct, usable Foundry output.
3. High visual quality.
4. Ease of authoring and iterating on grammars and terrain packs.
5. Performance and dependency minimization.

Performance is not currently a design driver. Dependencies are acceptable when
they improve the system, provided they are open source, usable from Ruby, and
available on macOS.

## Initial proving ground

The first meaningful end-to-end target is a forest path battlemap. It should be
large enough for a typical encounter, visually convincing, and usable directly
in Foundry with its play-relevant metadata configured.

This example should drive abstractions rather than merely demonstrate them. It
should exercise terrain generation, path structure, asset composition,
determinism, warnings, and Foundry export. Later terrain types such as caves,
dungeons, and city streets should test whether those abstractions truly compose
or need to evolve.

## Explicit non-goals

The following are outside the current vision:

- encounter or creature generation;
- narrative generation;
- audio or ambient-sound processing;
- world-scale or whole-region generation;
- general 3D map generation;
- export to VTT platforms other than Foundry.

Foundry's 2.5D capabilities and support for the Levels module are not excluded
by the 3D non-goal.

## Signs of success

FoundryMap is succeeding when:

- a useful battlemap can be produced from an intent at any supported level of
  abstraction;
- a routine forest encounter map is ready faster than manually finding,
  compositing, walling, and lighting a map;
- repeated generation is deterministic and failures can be reproduced;
- new terrain ideas can be expressed and iterated without rewriting the whole
  generator;
- components created by different grammar approaches can be combined;
- output is attractive enough to match a game master's preferred illustrated
  map style and complete enough to import and play in Foundry.

