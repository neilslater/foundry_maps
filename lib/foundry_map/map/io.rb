# frozen_string_literal: true

require 'json'
require 'fileutils'

module FoundryMap
  class Map
    # load and save routines for map objects
    module IO
      # @param base [Class] class including this module
      # @return [void]
      def self.included(base)
        base.extend(ClassMethods)
      end

      # ===== Instance methods =====

      # Saves:
      #   <base>_walls.json
      #   <base>_graphic_<layer>.png
      #   <base>_categories_<layer>.png
      #   <base>_exclusion_<layer>.png
      #
      # @param base_path [String] path prefix used to derive output filenames
      # @return [nil]
      def save(base_path)
        dir = File.dirname(base_path)
        FileUtils.mkdir_p(dir)

        save_walls!(base_path)
        save_graphics_group!(@graphics,   base_path, 'graphic')
        save_graphics_group!(@categories, base_path, 'category')
        save_graphics_group!(@exclusion,  base_path, 'exclusion')
        nil
      end

      # ===== Class methods =====
      module ClassMethods
        # Loads any files that exist; all groups are optional.
        #
        # @param base_path [String] path prefix used to find map files
        # @return [FoundryMap::Map]
        def load(base_path)
          check_load_exists!(base_path)
          walls      = load_walls(base_path)
          graphics   = load_layer_group(base_path, 'graphic',    FoundryMap::Map::ALLOWED_GRAPHIC_LAYERS)
          categories = load_layer_group(base_path, 'category',   FoundryMap::Map::ALLOWED_CATEGORY_LAYERS)
          exclusion  = load_layer_group(base_path, 'exclusion',  FoundryMap::Map::ALLOWED_EXCLUSION_LAYERS)

          FoundryMap::Map.new(walls:, graphics:, categories:, exclusion:)
        end

        private

        def check_load_exists!(base_path)
          return if Dir.glob("#{base_path}_*.png").any?

          raise "No graphics found on path '#{base_path}'"
        end

        def load_walls(base_path)
          json_path = "#{base_path}_walls.json"
          return [] unless File.exist?(json_path)

          parsed = JSON.parse(File.read(json_path))
          Array(parsed).map { |h| FoundryMap::WallSegment.new(h) }
        end

        def load_layer_group(base_path, group_name, allowed_layers)
          allowed_layers.each_with_object({}) do |layer, h|
            path = "#{base_path}_#{group_name}_#{layer}.png"
            next unless File.exist?(path)

            h[layer] = FoundryMap::Graphic.load(path)
          end
        end
      end

      private

      # ----- instance helpers -----

      def save_walls!(base_path)
        return if @walls.nil? || @walls.empty?

        json_path = "#{base_path}_walls.json"
        payload   = @walls.map(&:to_h)
        File.write(json_path, JSON.pretty_generate(payload))
      end

      def save_graphics_group!(hash, base_path, group_name)
        return if hash.nil? || hash.empty?

        hash.each do |layer, graphic|
          next unless graphic.is_a?(FoundryMap::Graphic)

          graphic.save("#{base_path}_#{group_name}_#{layer}.png")
        end
      end
    end
  end
end
