# frozen_string_literal: true

module FoundryMap
  class Graphic
    # Implementation of composite, using a single Vector offset.
    # Requires host class to provide: #image, @image, #coerce_to_cloned_image
    module Composite
      # Composite another image on top of this image.
      # Returns a NEW Graphic (non-mutating).
      #
      # @param graphic [String, Magick::Image, Magick::ImageList, FoundryMap::Graphic]
      # @param offset [FoundryMap::Vector, Array(Integer,Integer), Hash{x:,y:}] default (0,0)
      # @param compose [String, Symbol, Integer] default 'Over'
      # @param opacity [Numeric] 0..100 overall opacity applied to the source before compositing
      # @param mask [Hash,nil] forwarded to ApplyMask if included (optional)
      #
      # @return [FoundryMap::Graphic]
      def composite(graphic:, offset: Vector.zero, compose: "Over", opacity: 100, mask: nil)
        out = composed_image(graphic:, offset:, compose:, opacity:, mask:)
        self.class.new(out)
      end

      # Mutating variant. Updates @image and returns self.
      def composite!(graphic:, offset: Vector.zero, compose: "Over", opacity: 100, mask: nil)
        @image = composed_image(graphic:, offset:, compose:, opacity:, mask:)
        self
      end

      private

      def composed_image(graphic:, offset:, compose:, opacity:, mask:)
        base = image
        src  = coerce_to_cloned_image(graphic)
        vec  = Vector.coerce(offset)

        src = apply_mask_to_composite(src, mask) if mask

        apply_opacity_to_composite(src, opacity)

        op = coerce_compose_operator(compose)
        base.composite(src, vec.x, vec.y, op)
      end

      def apply_opacity_to_composite(src, opacity)
        # Uniform overall opacity on the source
        return unless opacity && opacity < 100

        factor = opacity.to_f / 100.0
        src.alpha(Magick::ActivateAlphaChannel)
        src.opacity = ((1.0 - factor) * Magick::QuantumRange).to_i
      end

      def apply_mask_to_composite(src, mask)
        tmp = self.class.new(src)
        tmp.apply_mask!(**mask)
        tmp.image
      end

      def coerce_compose_operator(operator)
        return operator if operator.is_a?(Integer)

        const = "#{operator}CompositeOp"
        raise ArgumentError, "Unknown compose operator: #{operator.inspect}" unless Magick.const_defined?(const)

        Magick.const_get(const)
      end
    end
  end
end
