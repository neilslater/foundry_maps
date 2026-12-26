# frozen_string_literal: true

require 'foundry_map'
require 'tempfile'
require 'zlib'

# Repeatable path-only calibration independent of any installed asset pack.
module Paths
  TOPOLOGY = JSON.parse(File.read(File.join(__dir__, 'woodland.json'))).freeze
  SEEDS = [0, 1, 42, 123_456_789].freeze
  REVIEWS = [42, 0, 1, 42, 123_456_789, 42, 1, 0, 42, 1, 42, 42, 123_456_789].freeze
  BASE = JSON.parse(File.read(File.expand_path('../../examples/mixed-woodland.json', __dir__))).freeze

  module_function

  def configuration(seed, triples)
    branches = triples.map.with_index do |(bearing, width, wind), index|
      { id: "b#{index}", bearing_degrees: bearing, width_squares: width, windiness: wind }
    end
    BASE.merge('seed' => seed, 'branches' => branches)
  end

  def fixed
    widths = [1, 2, 3]
    widths.product([0, 25, 50, 75, 100], [0, 22.5, 45, 89], SEEDS + [2_147_483_647]).each do |w, v, a, s|
      yield 'single', s, [[a, w, v]]
    end
    (0...360).step(45) { |a| [0, 42].each { |s| yield 'rotation', s, [[a, 2, 50]] } }
    TOPOLOGY.each { |key, value| SEEDS.each { |s| yield key, s, value } }
    turns(widths) { |*args| yield(*args) }
  end

  def turns(widths)
    widths.product([20, 30, 45, 60, 90, 120, 150, 180], [0, 45, 350], SEEDS).each do |w, gap, a, s|
      yield 'turn', s, [[a, w, 0], [(a + gap) % 360, w, 0]]
    end
  end

  def sweeps
    [[[22.5, 1, 100]], [[45, 3, 100]], [[315, 3, 100], [120, 3, 100]], TOPOLOGY['T09'],
     TOPOLOGY['T12'].map { |a, w, _| [a, w, 75] }, TOPOLOGY['T13']]
  end

  def cases(holdout, &)
    fixed(&)
    sweeps.each_with_index do |branches, i|
      [*(0...100), *(holdout...(holdout + 25))].each { |seed| yield "S#{i + 1}", seed, branches }
    end
  end

  def check(file, doc)
    File.write(file, JSON.generate(doc))
    config = FoundryMap::MixedWoodland::Configuration.new(file)
    layout = FoundryMap::MixedWoodland::Layout.new(config)
    masks = Zlib.deflate(layout.corridor + layout.clearing)
    { config: config.data, attempts: layout.attempts, masks: [masks].pack('m0'), hash: Digest::SHA256.hexdigest(layout.corridor) }
  rescue FoundryMap::MixedWoodland::Exhausted => e
    { config: config.data, attempts: e.attempts }
  end

  def valid?(file, key, doc, output)
    result = check(file, doc)
    reversed = doc.merge('branches' => doc['branches'].reverse)
    raise 'permutation' unless doc == reversed || check(file, reversed) == result

    warn "Exhausted #{key} #{doc['seed']}" unless result[:hash]
    output.write(JSON.generate(result.merge(key:, seed: doc['seed'])), "\n")
    result.key?(:hash) || %w[T13 S6].include?(key)
  end
end

if $PROGRAM_NAME == __FILE__
  $stdout.sync = true
  valid = true
  Tempfile.create do |file|
    Paths.cases(Integer(ARGV.fetch(0))) do |key, seed, triples|
      valid &= Paths.valid?(file.path, key, Paths.configuration(seed, triples), $stdout)
    end
  end
  exit valid
end
