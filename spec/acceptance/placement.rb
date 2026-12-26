# frozen_string_literal: true

require_relative 'paths'
require 'logger'

# Isolate the active-list comparison from the public placement algorithm.
module PlacementStudy
  Woodland = FoundryMap::MixedWoodland

  # Change only canopy candidate positions. The normal evaluator, variants,
  # angles, exposure and five-site budget remain in effect.
  class Disc < Woodland::Planting
    private

    def populate
      @random = @config.random('placement/study/active')
      @active = []
      super
    end

    def request(slot, candidate, sites)
      return super unless @biome.render[@layer] == 'canopy'

      parent = @active.sample(random: @random)
      count = objects.size
      super(slot, candidate, parent ? proposals(parent, candidate.asset.width, sites) : sites)
      update(parent, count)
    end

    def update(parent, count)
      child = objects.last if objects.size > count
      @active.delete(parent) if !child || child.attempt == 5
      @active << child if child
    end

    def proposals(parent, width, sites)
      radius = 10 * (width + parent.asset.width)
      sites.first(4).map do |fallback|
        pair = sample(parent, radius)
        pair.all? { |v| v.between?(0, 799) } ? pair : fallback
      end << sites.last
    end

    def displacement(radius)
      Complex.polar(radius * Math.sqrt(1 + (3 * @random.rand)), 2 * Math::PI * @random.rand)
    end

    def sample(parent, radius)
      delta = displacement(radius)
      [(parent.x / 5) + delta.real.round, (parent.y / 5) + delta.imag.round]
    end
  end

  # Rebuild every candidate from the recorded transform and test it on
  # fresh layer canvases, in original acceptance order.
  class Replay
    def initialize(pack, layout)
      @check = FoundryMap::Placement::Evaluator.new(rules: pack.rules)
      @layers = pack.rules.layers.to_h { |key| [key, FoundryMap::RasterMask.blank(width: 800, height: 800)] }
      @layers['ground-claim'] = FoundryMap::RasterMask.new(Woodland::Raster.gray(800, layout.corridor))
      @obstacles = Woodland::Obstacles.new(layout.corridor)
    end

    def verify(item)
      local = Woodland::Candidate.new(item.asset, item.angle)
      offset = local.offset(item.x / 5, item.y / 5)
      raise 'wall on path' if @obstacles.blocked?(item.walls)
      return if @check.place!(accumulated: @layers, candidate: local.masks, offset:).accepted?

      raise "conflicting placement #{item.ordinal}"
    end
  end

  module_function

  def nearest(oaks)
    oaks.map do |tree|
      (oaks - [tree]).map { |other| Math.hypot(other.x - tree.x, other.y - tree.y) / 20 }.min
    end
  end

  def measure(config, pack, sampler)
    layout = Woodland::Layout.new(config)
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    plan = sampler.new(config, pack, layout, Logger.new(nil))
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
    report(plan, pack, layout, elapsed)
  end

  def report(plan, pack, layout, elapsed)
    replay = Replay.new(pack, layout)
    plan.objects.each { |item| replay.verify(item) }
    trees = plan.objects.select { |item| pack.render[item.layer] == 'canopy' }
    { elapsed:, counts: plan.counts, nearest_ft: nearest(trees), objects: plan.objects.map(&:record) }
  end
end

if $PROGRAM_NAME == __FILE__
  pack = FoundryMap::MixedWoodland::Biome.new(ARGV.fetch(0))
  mode = { 'uniform' => FoundryMap::MixedWoodland::Planting, 'disc' => PlacementStudy::Disc }.fetch(ARGV.fetch(1))
  config = FoundryMap::MixedWoodland::Configuration.new(ARGV.fetch(2))
  File.write(ARGV.fetch(3), JSON.generate(PlacementStudy.measure(config, pack, mode)))
end
