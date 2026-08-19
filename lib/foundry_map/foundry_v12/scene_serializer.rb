# frozen_string_literal: true

require "json"

module FoundryMap
  # Foundry Virtual Tabletop version 12 integration boundary.
  module FoundryV12
    # Pure builder for a minimal importable Foundry v12 Scene document.
    # The fixed v12 document shape is intentionally kept visible in this class.
    class SceneSerializer # rubocop:disable Metrics/ClassLength
      # @param name [String] non-empty Scene name
      # @param background_src [String] non-empty complete Foundry-visible background source
      # @param width [Integer] positive image width in pixels
      # @param height [Integer] positive image height in pixels
      # @param grid_size [Integer] positive square-grid size in pixels
      # @param grid_distance [Numeric] positive finite in-world grid distance
      # @param grid_units [String] non-empty distance units
      # @param walls [Array<FoundryMap::WallSegment>] Scene wall documents
      # rubocop:disable Metrics/ParameterLists
      def initialize(name:, background_src:, width:, height:, grid_size:, grid_distance:, grid_units:, walls:)
        @name = copy_non_empty_string(name, "name")
        @background_src = copy_non_empty_string(background_src, "background_src")
        @width = positive_integer(width, "width")
        @height = positive_integer(height, "height")
        @grid_size = positive_integer(grid_size, "grid_size")
        @grid_distance = positive_number(grid_distance, "grid_distance")
        @grid_units = copy_non_empty_string(grid_units, "grid_units")
        @walls = copy_walls(walls)
      end
      # rubocop:enable Metrics/ParameterLists

      # Build a fresh, deeply owned Foundry v12 Scene hash.
      # @return [Hash]
      def to_h # rubocop:disable Metrics/MethodLength
        {
          "name" => @name.dup,
          "navigation" => true,
          "navOrder" => 0,
          "navName" => "",
          "background" => background,
          "foreground" => nil,
          "foregroundElevation" => 20,
          "thumb" => nil,
          "width" => @width,
          "height" => @height,
          "padding" => 0,
          "initial" => { "x" => nil, "y" => nil, "scale" => 0.5 },
          "backgroundColor" => "#999999",
          "grid" => grid,
          "tokenVision" => true,
          "fog" => fog,
          "environment" => environment,
          "drawings" => [],
          "tokens" => [],
          "lights" => [],
          "notes" => [],
          "sounds" => [],
          "regions" => [],
          "templates" => [],
          "tiles" => [],
          "walls" => @walls.map { |wall| deep_dup(wall.to_h) },
          "playlist" => nil,
          "playlistSound" => nil,
          "journal" => nil,
          "journalEntryPage" => nil,
          "weather" => "",
          "folder" => nil,
          "flags" => {}
        }
      end

      # Serialize a fresh Scene hash as JSON.
      # @param options [Array<Object>] options forwarded to +Hash#to_json+
      # @return [String]
      def to_json(*options) = to_h.to_json(*options)

      private

      def copy_non_empty_string(value, name)
        raise ArgumentError, "#{name} must be a non-empty String" unless value.is_a?(String) && !value.empty?

        value.dup.freeze
      end

      def positive_integer(value, name)
        return value if value.is_a?(Integer) && value.positive?

        raise ArgumentError, "#{name} must be a positive Integer"
      end

      def positive_number(value, name)
        unless value.is_a?(Numeric) && !value.is_a?(Complex)
          raise ArgumentError, "#{name} must be a positive finite number"
        end

        number = value.is_a?(Integer) ? value : value.to_f
        return number if number.finite? && number.positive?

        raise ArgumentError, "#{name} must be a positive finite number"
      end

      def copy_walls(walls)
        unless walls.is_a?(Array) && walls.all?(WallSegment)
          raise ArgumentError, "walls must be an Array<FoundryMap::WallSegment>"
        end

        walls.map(&:clone).freeze
      end

      def deep_dup(value) = Marshal.load(Marshal.dump(value))

      def background # rubocop:disable Metrics/MethodLength
        {
          "src" => @background_src.dup,
          "anchorX" => 0,
          "anchorY" => 0,
          "offsetX" => 0,
          "offsetY" => 0,
          "fit" => "fill",
          "scaleX" => 1,
          "scaleY" => 1,
          "rotation" => 0,
          "tint" => "#ffffff",
          "alphaThreshold" => 0
        }
      end

      def grid
        {
          "type" => 1,
          "size" => @grid_size,
          "style" => "solidLines",
          "thickness" => 1,
          "color" => "#000000",
          "alpha" => 0.2,
          "distance" => @grid_distance,
          "units" => @grid_units.dup
        }
      end

      def fog
        {
          "exploration" => true,
          "overlay" => nil,
          "colors" => { "explored" => nil, "unexplored" => nil }
        }
      end

      def environment # rubocop:disable Metrics/MethodLength
        {
          "darknessLevel" => 0,
          "darknessLock" => false,
          "globalLight" => global_light,
          "cycle" => true,
          "base" => { "hue" => 0, "intensity" => 0, "luminosity" => 0, "saturation" => 0, "shadows" => 0 },
          "dark" => {
            "hue" => 0.7138888888888889,
            "intensity" => 0,
            "luminosity" => -0.25,
            "saturation" => 0,
            "shadows" => 0
          }
        }
      end

      def global_light # rubocop:disable Metrics/MethodLength
        {
          "enabled" => true,
          "alpha" => 0.5,
          "bright" => false,
          "color" => nil,
          "coloration" => 1,
          "luminosity" => 0,
          "saturation" => 0,
          "contrast" => 0,
          "shadows" => 0,
          "darkness" => { "min" => 0, "max" => 1 }
        }
      end
    end
  end
end
