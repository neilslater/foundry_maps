# frozen_string_literal: true

require "rmagick"

module FoundryMap
  class Graphic
    # Implementation of apply_mask, separate for simpler management
    module ApplyMask
      # Apply a mask to the current image's alpha channel.
      # Returns a NEW Graphic (non-mutating).
      #
      # @param graphic [String, Magick::Image, Magick::ImageList, FoundryMap::Graphic]
      # @param use_alpha [Boolean] if true, derive mask from the mask image's alpha channel
      # @param negate [Boolean] if true, invert mask values
      # @param feather [Numeric] Gaussian blur sigma to soften the mask
      #
      # @return [FoundryMap::Graphic]
      def apply_mask(graphic:, use_alpha: false, negate: false, feather: 0)
        masked = masked_image(graphic: graphic, use_alpha: use_alpha, negate: negate, feather: feather)
        self.class.new(masked) # clone in initialize is fine
      end

      # Mutating version. Updates @image and returns self.
      def apply_mask!(graphic:, use_alpha: false, negate: false, feather: 0)
        @image = masked_image(graphic: graphic, use_alpha: use_alpha, negate: negate, feather: feather)
        self
      end

      private

      # Build the result image by copying the (processed) mask's intensity into dest alpha.
      def masked_image(graphic:, use_alpha:, negate:, feather:)
        dst = image.copy

        mask = coerce_to_cloned_image(graphic)
        mask = preprocessed_mask(mask:, use_alpha:, negate:, feather:)

        dst_initial_alpha = dst.alpha?
        dst.alpha(Magick::ActivateAlphaChannel)

        if dst_initial_alpha || !use_alpha
          existing = extract_alpha(dst)
          mask = existing.composite(mask, 0, 0, Magick::MultiplyCompositeOp)
        end

        copy_mask_into_alpha(dst, mask)
      end

      def preprocessed_mask(mask:, use_alpha:, negate:, feather:)
        mask = if use_alpha
                 extract_alpha(mask)
               else
                 mask.alpha(Magick::DeactivateAlphaChannel)
                 mask
               end

        # 3) Optional negate toggle
        mask.negate! if negate

        # 4) Optional feather (blur)
        mask.blur_image!(0, feather) if feather&.positive?

        mask
      end

      # Robustly copy the mask's intensity into dst's alpha channel across RMagick versions.
      # White (max) -> fully opaque; Black (0) -> fully transparent.
      def copy_mask_into_alpha(dst_img, mask_img)
        dst_img.composite_channel(mask_img, 0, 0, Magick::CopyAlphaCompositeOp)
      end

      def extract_alpha(img)
        img.channel(Magick::AlphaChannel)
      end
    end
  end
end
