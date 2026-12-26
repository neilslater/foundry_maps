# frozen_string_literal: true

require 'optparse'

module FoundryMap
  class MixedWoodland
    # Standalone file interface for the woodland generator.
    class Command
      # CLI value options, described in --help.
      OPTIONS = {
        'config' => 'Map configuration JSON', 'biome' => 'Local biome manifest JSON',
        'image' => 'Background WebP output', 'background-src' => 'Foundry background path or URL',
        'scene' => 'Foundry v12 Scene JSON output',
        'difficulty-image' => 'Marker WebP output for marked biomes',
        'difficulty-src' => 'Foundry tile path or URL for marked biomes',
        'metadata' => 'Optional generation record JSON', 'debug-dir' => 'Optional parent for path masks'
      }.freeze

      # Parse one invocation. Returns the process exit code.
      def self.run(argv)
        options = {}
        parser = flags(options)
        return puts(parser) || 0 if argv.include?('--help')

        raise ArgumentError, parser.to_s unless argv.shift == 'mixed-woodland'

        parser.parse!(argv)
        raise ArgumentError, "Unexpected arguments #{argv.join(' ')}" unless argv.empty?

        execute(options)
      rescue StandardError => e
        warn "foundry-map: #{e.message}"
        1
      end

      def self.execute(options)
        generator = MixedWoodland.new(config: options.fetch(:config), biome: options.fetch(:biome))
        generator.generate(**options.except(:config, :biome))
        0
      end

      def self.flags(options)
        OptionParser.new do |parser|
          parser.banner = 'Usage: foundry-map mixed-woodland [options]'
          OPTIONS.each do |name, help|
            parser.on("--#{name} VALUE", help) { |v| options[name.tr('-', '_').to_sym] = v }
          end
          parser.on('--overwrite', 'Allow replacement of all requested outputs') { options[:overwrite] = true }
        end
      end

      private_class_method :flags, :execute
    end
  end
end
