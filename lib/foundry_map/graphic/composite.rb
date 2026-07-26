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
      #
      # @param graphic [String, Magick::Image, Magick::ImageList, FoundryMap::Graphic]
      # @param offset [FoundryMap::Vector, Array(Integer,Integer), Hash{x:,y:}] default (0,0)
      # @param compose [String, Symbol, Integer] default 'Over'
      # @param opacity [Numeric] 0..100 overall opacity applied to the source before compositing
      # @param mask [Hash,nil] forwarded to ApplyMask if included (optional)
      # @return [self]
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

        src = apply_opacity_to_composite(src, opacity)

        op = coerce_compose_operator(compose)
        return legacy_alpha_composite(base, src, vec, op) if legacy_alpha_composite?(src, op)

        base.composite(src, vec.x, vec.y, op)
      end

      def apply_opacity_to_composite(src_img, opacity_percent)
        f = opacity_percent.to_f / 100.0
        return src_img if f >= 0.999

        # Extract current alpha as grayscale intensity
        alpha_img = extract_alpha(src_img)
        # Multiply everything by opacity
        alpha_img.quantum_operator(Magick::MultiplyQuantumOperator, f)

        # Ensure dest has alpha channel
        dst = src_img.copy
        dst.alpha(Magick::ActivateAlphaChannel)

        # Copy blended mask into alpha channel
        copy_mask_into_alpha(dst, alpha_img)
      end

      def apply_mask_to_composite(src, mask)
        tmp = self.class.new(src)
        tmp.apply_mask!(**mask)
        tmp.image
      end

      def legacy_alpha_composite?(src, operator)
        src.alpha? && [Magick::DifferenceCompositeOp, Magick::ScreenCompositeOp].include?(operator)
      end

      def legacy_alpha_composite(base, src, vec, operator)
        src_for_operator = src.copy
        src_for_operator.alpha(Magick::DeactivateAlphaChannel)

        operator_result = base.composite(src_for_operator, vec.x, vec.y, operator)
        operator_layer = operator_result.copy
        operator_layer.alpha(Magick::ActivateAlphaChannel)
        operator_layer = copy_mask_into_alpha(operator_layer, offset_alpha_mask(base, src, vec))

        base.composite(operator_layer, 0, 0, Magick::OverCompositeOp)
      end

      def offset_alpha_mask(base, src, vec)
        alpha = extract_alpha(src)
        mask = Magick::Image.new(base.columns, base.rows) { |img| img.background_color = "black" }

        mask.composite(alpha, vec.x, vec.y, Magick::OverCompositeOp)
      end

      def coerce_compose_operator(operator)
        return operator if operator.is_a?(Magick::CompositeOperator)

        const = "#{operator}CompositeOp"
        raise ArgumentError, "Unknown compose operator: #{operator.inspect}" unless Magick.const_defined?(const)

        Magick.const_get(const)
      end
    end
  end
end
