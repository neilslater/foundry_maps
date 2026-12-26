# frozen_string_literal: true

require 'fileutils'

module FoundryMap
  class MixedWoodland
    # A single run. Holds transient masks separately from the stable record.
    class Generation
      # Create a fresh generation context for one invocation.
      def initialize(config, biome, logger, record)
        @config = config
        @biome = biome
        @logger = logger
        @record = record
      end

      # Generate all requested artifacts into the staging directory.
      def run(paths, debug)
        @record[:biome] = @biome.identity
        validate_media(paths)
        directory = diagnostics(debug)
        generate(paths, directory)
        @logger.info { "Staged #{objects.size} objects and #{@record[:wall_count]} walls" }
      end

      private

      def validate_media(paths)
        marker = !@biome.materials.marker.nil?
        if marker != paths.key?(:difficulty_image) || marker != !@record[:difficulty_src].nil?
          raise ArgumentError, 'difficulty-image and difficulty-src required exactly when marker is present'
        end

        check_sources
      end

      def check_sources
        sources = @record.values_at(:background_src, :difficulty_src).compact
        invalid = sources.any? { |src| !src.is_a?(String) || src.strip.empty? }
        raise ArgumentError, 'missing media source' if !@record[:background_src] || invalid
        raise ArgumentError, 'duplicate media source' unless sources.uniq == sources
      end

      def diagnostics(root)
        return unless root

        FileUtils.mkdir_p(root)
        folder = @record[:debug] = Dir.mktmpdir('woodland-', root)
        File.write(File.join(folder, 'incomplete'), '')
        folder
      end

      def generate(paths, directory)
        @record[:phase] = 'layout'
        layout = Layout.new(@config)
        @record[:attempts] = layout.attempts
        debug_masks(layout, directory) if directory
        @record[:phase] = 'placement'
        @planting = Planting.new(@config, @biome, layout, @logger)
        @record.merge!(counts: @planting.counts, objects: objects.map(&:record))
        warn_empty if objects.empty?
        render(paths, layout)
      end

      def warn_empty
        message = 'No objects placed. Check the densities and ground claims.'
        @record[:warnings] << message
        @logger.warn(message)
      end

      def objects = @planting.objects

      def render(paths, layout)
        @record[:phase] = 'terrain'
        base = Terrain.new(@config, @biome.materials, layout).paint(@planting.exposure)
        output = Output.new(paths, @record)
        output.render(Composition.new(@planting, @biome.materials), base)
        output.documents(@planting)
      end

      def debug_masks(layout, directory)
        masks = { 'corridor' => layout.corridor, 'clearing' => layout.clearing }
        layout.masks.each_with_index { |data, i| masks["arm-#{i}"] = data }
        masks.each do |key, bytes|
          Raster.gray(800, bytes).write(File.join(directory, "#{key}.png"))
        end
      end
    end
  end
end
