# frozen_string_literal: true

require_relative 'foundry_v12/woodland'
require_relative 'mixed_woodland/validation'
require_relative 'mixed_woodland/configuration'
require_relative 'mixed_woodland/resources'
require_relative 'mixed_woodland/materials'
require_relative 'mixed_woodland/variant'
require_relative 'mixed_woodland/biome'

module FoundryMap
  # Seeded path generation with an independently supplied woodland asset pack.
  class MixedWoodland
    # Default INFO output. Callers can inject a Ruby Logger for debug messages.
    class Console
      # Write progress to the console.
      def info
        Kernel.warn("INFO  #{yield}")
      end

      # Surface recoverable generation issues.
      def warn(message)
        Kernel.warn("WARN  #{message}")
      end

      # Avoid formatting rejected placement details at the default log level.
      def debug; end
    end

    # Check every resource and optionally the encounter, without laying out or rendering a map.
    #
    # @param biome [String] path to a woodland manifest
    # @param config [String, nil] optional map configuration path
    # @return [Hash] the same biome identity and resource checksums recorded by #generate
    # @raise [ArgumentError] if a document or referenced resource is missing or invalid
    def self.validate(biome:, config: nil)
      Configuration.new(File.expand_path(config)) unless config.nil?
      Biome.new(File.expand_path(biome)).identity
    end

    # Configure the generator with local JSON paths and an optional Ruby logger.
    def initialize(config:, biome:, logger: Console.new)
      @config_path = File.expand_path(config)
      @pack_path = File.expand_path(biome)
      @logger = logger
    end

    # Write a complete map. Explicit media sources are the names Foundry will see.
    # @return [Hash] structured generation record, also written when metadata is requested
    def generate(image:, background_src:, scene:, difficulty_image: nil, difficulty_src: nil,
                 metadata: nil, debug_dir: nil, overwrite: false)
      paths = { image:, difficulty_image:, metadata:, scene: }
      record = { background_src:, difficulty_src:, phase: 'validation', warnings: [], runtime: runtime }
      destinations = Destinations.new(paths, inputs, overwrite, debug_dir:)
      Publication.new(destinations, record).write { |staged| prepare(record).run(staged, debug_dir) }
      finish_diagnostics(record[:debug]) if record[:debug]
      record.merge(phase: 'complete')
    rescue StandardError => e
      @logger.warn("#{record[:phase]} failed: #{e.message}")
      raise
    end

    private

    def finish_diagnostics(directory)
      File.unlink(File.join(directory, 'incomplete'))
    rescue SystemCallError => e
      @logger.warn("Published map, could not remove debug flag: #{e.message}")
    end

    def runtime
      { ruby: RUBY_DESCRIPTION, graphics: Magick::Long_version, encoder: 'WEBP', quality: 80,
        marker: 'lossless', calibration: 'mixed-woodland-1', version: VERSION }
    end

    def prepare(record)
      config = Configuration.new(@config_path)
      record[:config] = config.data
      Generation.new(config, Biome.new(@pack_path), @logger, record)
    end

    def inputs
      names = [@config_path, @pack_path]
      manifest = JSON.parse(File.binread(@pack_path))
      references(manifest).each { |name| names << File.expand_path(name, File.dirname(@pack_path)) }
      names.uniq
    rescue JSON::ParserError, SystemCallError
      names
    end

    def references(obj)
      case obj
      when Hash
        return [obj['path']] if obj['path'].is_a?(String)

        references(obj.values)
      when Array then obj.flat_map { |child| references(child) }
      else []
      end
    end
  end
end

require_relative 'mixed_woodland/layout'

if File.file?(File.expand_path("../../ext/woodland/woodland_native.#{RbConfig::CONFIG['DLEXT']}", __dir__))
  require_relative '../../ext/woodland/woodland_native'
else
  require 'foundry_map/woodland_native'
end
require_relative 'mixed_woodland/raster'
require_relative 'mixed_woodland/obstacles'
require_relative 'mixed_woodland/exposure'
require_relative 'mixed_woodland/planting'
require_relative 'mixed_woodland/terrain'
require_relative 'mixed_woodland/composition'
require_relative 'mixed_woodland/publication'
require_relative 'mixed_woodland/output'
require_relative 'mixed_woodland/generation'
