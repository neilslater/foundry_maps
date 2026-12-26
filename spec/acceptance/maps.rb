# frozen_string_literal: true

require_relative 'paths'
require 'fileutils'
require 'foundry_map/mixed_woodland/command'

# Run selected review cases as independent invocations of the delivered CLI.
module Maps
  module_function

  def review(root, pack, index)
    name = format('T%<i>02d', i: index)
    dir = File.join(root, name)
    FileUtils.mkdir_p(dir)
    config = Paths.configuration(Paths::REVIEWS.fetch(index), Paths::TOPOLOGY.fetch(name))
    config['scene_name'] = "Mixed woodland #{name}"
    File.write(File.join(dir, 'config.json'), JSON.pretty_generate(config))
    generate(name, arguments(dir, pack, name))
  end

  def generate(name, args)
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    abort name unless FoundryMap::MixedWoodland::Command.run(args).zero?

    warn "#{name} elapsed #{Process.clock_gettime(Process::CLOCK_MONOTONIC) - start} seconds"
  end

  def arguments(dir, pack, name)
    ['mixed-woodland', '--config', File.join(dir, 'config.json'), '--biome', pack,
     '--image', File.join(dir, "#{name}.webp"), '--background-src', "woodland/#{name}.webp",
     '--difficulty-image', File.join(dir, "#{name}-difficulty.webp"),
     '--difficulty-src', "woodland/#{name}-difficulty.webp",
     '--scene', File.join(dir, "#{name}.json"), '--metadata', File.join(dir, 'record.json')]
  end
end

Maps.review(ARGV.fetch(0), ARGV.fetch(1), Integer(ARGV.fetch(2))) if $PROGRAM_NAME == __FILE__
