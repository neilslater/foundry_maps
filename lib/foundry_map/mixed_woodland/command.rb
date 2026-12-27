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

      # Every map needs two inputs, two output files and a Foundry background path.
      REQUIRED = %i[config biome image background_src scene].freeze

      # Parse one invocation. Returns the process exit code.
      def self.run(argv)
        options = {}
        parser = flags(options)
        return puts(parser) || 0 if argv.include?('--help')

        parse(parser, argv)
        execute(options)
      rescue StandardError => e
        warn "foundry-map: #{e.message}"
        warn 'Run foundry-map mixed-woodland --help for usage.' if e.is_a?(OptionParser::ParseError)
        1
      end

      def self.parse(parser, argv)
        raise ArgumentError, parser.to_s unless argv.shift == 'mixed-woodland'

        parser.parse!(argv)
        raise OptionParser::InvalidArgument, "Unexpected arguments #{argv.join(' ')}" unless argv.empty?
      end

      def self.execute(options)
        missing = REQUIRED - options.keys
        unless missing.empty?
          flags = missing.map { |key| "--#{key.to_s.tr('_', '-')}" }
          raise OptionParser::MissingArgument, flags.join(', ')
        end

        generator = MixedWoodland.new(config: options.fetch(:config), biome: options.fetch(:biome))
        generator.generate(**options.except(:config, :biome))
        0
      end

      def self.flags(options)
        OptionParser.new do |parser|
          parser.banner = 'Usage: foundry-map mixed-woodland [options]'
          OPTIONS.each do |name, help|
            key = name.tr('-', '_').to_sym
            label = REQUIRED.include?(key) ? "#{help} (required)" : help
            parser.on("--#{name} VALUE", label) { |v| options[key] = v }
          end
          parser.on('--overwrite', 'Allow replacement of all requested outputs') { options[:overwrite] = true }
        end
      end

      private_class_method :flags, :parse, :execute
    end
  end
end
