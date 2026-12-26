# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Textures and rendering parameters shared across the map.
    class Materials
      include Validation

      # Verified textures, overlay and styling.
      attr_reader :ground, :path, :marker, :grass, :shadow, :fraction, :shift

      # Validate material roles independently of the configured path count.
      def initialize(doc, resources)
        fields(doc, %w[ground path object_shadow], %w[grass difficulty_overlay])
        @resources = resources
        @ground = texture(doc['ground'])
        path_texture(doc['path'])
        overlay(doc['difficulty_overlay']) if doc.key?('difficulty_overlay')
        grass_settings(doc.fetch('grass', { 'coverage' => 0 }))
        shadow_settings(doc['object_shadow'])
      end

      private

      def texture(entry, extra = [])
        fields(entry, %w[image provenance] + extra)
        text(entry['provenance'], 'provenance')
        @resources.image(entry['image'], :texture, [2400, 2400])
      end

      def path_texture(entry)
        @path = texture(entry, %w[texture_fraction floor_offset_8bit])
        @fraction = number(entry['texture_fraction'], 'texture fraction', 0..1)
        @shift = number(entry['floor_offset_8bit'], 'floor offset', -255..255)
        raise ArgumentError, 'expected integer offset' unless shift.is_a?(Integer)
      end

      def overlay(entry)
        fields(entry, %w[image provenance])
        text(entry['provenance'], 'provenance')
        @marker = @resources.image(entry['image'], :marker, [100, 100])
      end

      def grass_settings(entry)
        fields(entry, %w[coverage], %w[light_preference])
        number(entry['coverage'], 'grass coverage', 0..1)
        number(entry.fetch('light_preference', 0), 'grass light preference', -1..1)
        @grass = entry
      end

      def shadow_settings(entry)
        distances = %w[spread_fraction sigma_fraction minimum_spread_squares minimum_sigma_squares]
        fields(entry, %w[color opacity] + distances)
        raise ArgumentError, 'shadow color' unless /\A#[a-fA-F0-9]{6}\z/.match?(text(entry['color'], 'color'))

        number(entry['opacity'], 'opacity', 0..1)
        distances.each { |key| number(entry[key], key, 0..) }
        @shadow = entry
      end
    end
  end
end
