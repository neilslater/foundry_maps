# frozen_string_literal: true

require_relative 'paths'
require 'fileutils'

# Fixed-seed alternatives for comparing joins and directional detail.
module Surfaces
  Woodland = FoundryMap::MixedWoodland

  class Alternating
    def initialize(first, second)
      @planes = [first, second, second, first].map { |texture| FoundryMap::TexturePlane.new(tile: texture) }
    end

    def window(**)
      @planes.shift.window(**)
    end
  end

  class Experiment < Woodland::Terrain
    attr_accessor :alternative

    private

    def mosaic
      return super unless alternative
      return repeat if alternative == :repeat

      joins = Woodland::Mosaic.new(field('joins/large', 125), field('joins/small', 27))
      tile = Alternating.new(@materials.ground, alternative)
      joins.windows(@config.random('texture/quadrants'), tile)
    end

    def repeat
      tile = FoundryMap::TexturePlane.new(tile: @materials.ground)
      tile.window(x: 0, y: 0, width: 4000, height: 4000).image
    end
  end

  module_function

  def render(dir, label, terrain, source)
    terrain.alternative = source
    image = terrain.paint("\xff".b * 640_000)
    image.write(File.join(dir, "#{label}.png"))
    image.destroy!
  end

  def compare(pack, config, second, dir)
    FileUtils.mkdir_p(dir)
    layout = Woodland::Layout.new(config)
    terrain = Experiment.new(config, pack.materials, layout)
    render(dir, 'repeat', terrain, :repeat)
    render(dir, 'alternate', terrain, Magick::Image.read(second).first)
    render(dir, 'baseline', terrain, nil)
    layout.detail.replace("\0" * layout.detail.bytesize)
    render(dir, 'isotropic', terrain, nil)
  end
end

if $PROGRAM_NAME == __FILE__
  pack = FoundryMap::MixedWoodland::Biome.new(ARGV.fetch(0))
  config = FoundryMap::MixedWoodland::Configuration.new(ARGV.fetch(1))
  Surfaces.compare(pack, config, ARGV.fetch(2), ARGV.fetch(3))
end
