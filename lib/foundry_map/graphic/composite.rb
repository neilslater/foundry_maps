# frozen_string_literal: true

require "rmagick"

module FoundryMap
  class Graphic
    module Composite
      # Composite another image on top of this image (mutates and returns self).
      #
      # @param graphic [String, Magick::Image, Magick::ImageList, FoundryMap::Graphic]
      # @param x [Numeric] default 0
      # @param y [Numeric] default 0
      # @param compose [String, Symbol, Integer] default 'Over'
      #   Accepts ImageMagick composite operators by name, e.g. 'Over', 'Multiply', 'DstOver'
      #   or a Magick::CompositeOperator constant.
      # @param opacity [Numeric] 0..100 overall opacity applied to the source before compositing (100 = unchanged)
      # @param mask [Hash,nil]  (reserved for future parity with Perl; requires #apply_mask if provided)
      #
      # @return [FoundryMap::Graphic] self
      def composite(graphic:, x: 0, y: 0, compose: "Over", opacity: 100, mask: nil)
        image = composite_image(graphic:, x:, y:, compose:, opacity:, mask:)
        self.class.new(image)
      end

      def composite!(graphic:, x: 0, y: 0, compose: "Over", opacity: 100, mask: nil)
        @image = composite_image(graphic:, x:, y:, compose:, opacity:, mask:)
        self
      end

      private

      def composite_image(graphic:, x:, y:, compose:, opacity:, mask:)
        src_img = _coerce_to_cloned_image_for_composite(graphic)

        # Optional mask step (parity with Perl). Only if host class implements #apply_mask
        if mask
          unless respond_to?(:apply_mask)
            raise ArgumentError, "mask option requires #apply_mask to be implemented on #{self.class}"
          end

          # Create a temporary wrapper for applying the mask to the source
          temp = self.class.new(src_img)
          temp.apply_mask(**mask, flatten: true) # expected future API parity
          src_img = temp.image
        end

        # Compose operator
        comp_op = _coerce_compose_operator(compose)

        # Apply overall opacity uniformly to the source (simple & portable).
        # Note: This sets a global opacity; it doesn't multiply existing alpha.
        if opacity && opacity < 100
          f = opacity.to_f / 100.0
          if src_img.respond_to?(:alpha)
            src_img.alpha(Magick::ActivateAlphaChannel)
          else
            src_img.matte = true
          end
          src_img.opacity = ((1.0 - f) * Magick::QuantumRange).to_i # 0=opaque, Q=transparent
        end

        # Composite and mutate self
        image.composite(src_img, x.to_i, y.to_i, comp_op)
      end

      # Accept String path, Image, ImageList (first), or Graphic; always returns a cloned Magick::Image.
      def _coerce_to_cloned_image_for_composite(value)
        case value
        when String
          Magick::Image.read(value).first
        when Magick::Image
          value.copy
        when Magick::ImageList
          value.first.copy
        when self.class
          value.image.copy
        else
          raise ArgumentError, "Unsupported image type for composite: #{value.class}"
        end
      end

      # Convert name/symbol to Magick::CompositeOperator
      def _coerce_compose_operator(op)
        return op if op.is_a?(Integer) # assume valid Magick::XXXCompositeOp

        const = "#{op}CompositeOp"
        raise ArgumentError, "Unknown compose operator: #{op.inspect}" unless Magick.const_defined?(const)

        Magick.const_get(const)
      end
    end
  end
end
