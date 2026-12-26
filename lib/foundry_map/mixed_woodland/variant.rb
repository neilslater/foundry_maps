# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Prepared images and authored geometry in one local coordinate system.
    class Variant
      include Validation

      # Asset identifier, physical size, local origin, images and optional ring.
      attr_reader :id, :width, :anchor, :image, :masks, :difficulty, :shadow, :walls

      # Load all resources before beginning generation.
      def initialize(doc, resources)
        @id = doc.fetch('id')
        check_identity(doc)
        @image = resources.image(doc['image'], :art)
        @size = [image.columns, image.rows]
        geometry(doc)
        layers(doc, resources)
      rescue ArgumentError => e
        raise ArgumentError, "variant #{id} — #{e.message}"
      end

      private

      def check_identity(doc)
        fields(doc, %w[id revision provenance image native_pixels_per_square width_squares placement_masks],
               %w[anchor difficulty shadow_source walls])
        text(doc['revision'], 'revision')
        text(doc['provenance'], 'provenance')
        raise ArgumentError, 'expected 100 px per square' unless doc['native_pixels_per_square'] == 100
      end

      def geometry(doc)
        raise ArgumentError, 'canvas must align with mask scales' unless @size.all? { |n| (n % 10).zero? }

        @width = number(doc['width_squares'], 'width', 0..(image.columns / 100.0))
        raise ArgumentError, 'width must be positive' unless width.positive?

        validate_anchor(doc.fetch('anchor', 'center'))
      end

      def validate_anchor(value)
        @anchor = value
        @anchor = @size.map { |n| n / 2.0 } if anchor == 'center'
        raise ArgumentError, 'anchor must be a pair' unless anchor.is_a?(Array) && anchor.length == 2

        anchor.zip(@size) { |v, n| number(v, 'anchor', 0..n) }
      end

      def layers(doc, resources)
        refs = doc['placement_masks']
        fields(refs, %w[ground-claim], %w[low-foliage high-foliage])
        @masks = refs.transform_values { |ref| resources.image(ref, :mask, scaled(5)) }
        @difficulty = resources.image(doc['difficulty'], :mask, scaled(10)) if doc.key?('difficulty')
        @shadow = resources.image(doc['shadow_source'], :mask, @size) if doc.key?('shadow_source')
        @walls = doc.key?('walls') ? resources.walls(doc['walls'], @size) : []
      end

      def scaled(scale) = @size.map { |n| n / scale }
    end
  end
end
