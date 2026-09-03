# frozen_string_literal: true

module FoundryMap
  class Graphic
    # Generates independent soft-shadow layers from image alpha or a greyscale mask.
    module ShadowLayer
      # Return a new Graphic containing only the shadow silhouette.
      #
      # @param color [Object] value accepted by RMagick as an image background colour
      # @param opacity [Numeric] shadow opacity percentage in 0..100
      # @param spread [Numeric] non-negative silhouette spread in pixels
      # @param blur [Numeric] non-negative Gaussian blur sigma in pixels
      # @param mask [String, Magick::Image, Magick::ImageList, FoundryMap::Graphic, nil]
      #   optional same-sized greyscale silhouette mask
      # @return [FoundryMap::Graphic]
      def shadow_layer(color:, opacity:, spread:, blur:, mask: nil)
        validate_shadow_percentage(opacity)
        validate_shadow_distance(spread, :spread)
        validate_shadow_distance(blur, :blur)

        silhouette = shadow_silhouette(mask)
        silhouette = spread_silhouette(silhouette, spread)
        silhouette = blur_silhouette(silhouette, blur)
        silhouette.quantum_operator(Magick::MultiplyQuantumOperator, opacity.to_f / 100.0)

        self.class.new(colored_shadow(color, silhouette), clone: false)
      end

      private

      def validate_shadow_percentage(value)
        return if finite_real?(value) && value.between?(0, 100)

        raise ArgumentError, "opacity must be a finite number from 0 through 100"
      end

      def validate_shadow_distance(value, name)
        return if finite_real?(value) && !value.negative?

        raise ArgumentError, "#{name} must be a finite non-negative number"
      end

      def finite_real?(value)
        value.is_a?(Numeric) && value.real? && value.finite?
      end

      def shadow_silhouette(mask)
        return alpha_silhouette if mask.nil?

        supplied_silhouette(mask)
      end

      def alpha_silhouette
        raise ArgumentError, "source image must have an active alpha channel" unless image.alpha?

        image.channel(Magick::AlphaChannel)
      end

      def supplied_silhouette(mask)
        validate_shadow_mask_container(mask)
        coerce_to_cloned_image(mask).tap do |silhouette|
          validate_shadow_mask(silhouette)
          silhouette.alpha(Magick::DeactivateAlphaChannel) if silhouette.alpha?
        end
      end

      def validate_shadow_mask_container(mask)
        return unless mask.is_a?(Magick::ImageList) && mask.empty?

        raise ArgumentError, "shadow mask must contain an image"
      end

      def validate_shadow_mask(silhouette)
        unless silhouette.columns == image.columns && silhouette.rows == image.rows
          raise ArgumentError, "shadow mask dimensions must match the source image"
        end
        return if silhouette.colorspace == Magick::GRAYColorspace

        raise ArgumentError, "shadow mask must use Magick::GRAYColorspace"
      end

      def spread_silhouette(silhouette, spread)
        return silhouette if spread.zero?

        silhouette.virtual_pixel_method = Magick::EdgeVirtualPixelMethod
        silhouette.morphology(
          Magick::DilateMorphology,
          1,
          Magick::KernelInfo.new("Disk:#{spread.to_f}")
        )
      end

      def blur_silhouette(silhouette, blur)
        return silhouette if blur.zero?

        silhouette.virtual_pixel_method = Magick::EdgeVirtualPixelMethod
        silhouette.blur_image(0, blur.to_f)
      end

      def colored_shadow(color, silhouette)
        color_layer = solid_color_layer(color)
        combined_silhouette = combine_color_alpha(color_layer, silhouette)
        color_layer.alpha(Magick::ActivateAlphaChannel)
        color_layer.composite_channel(combined_silhouette, 0, 0, Magick::CopyAlphaCompositeOp)
      end

      def solid_color_layer(color)
        Magick::Image.new(image.columns, image.rows) { |canvas| canvas.background_color = color }
      rescue StandardError => e
        raise ArgumentError, "color is not accepted by RMagick: #{e.message}"
      end

      def combine_color_alpha(color_layer, silhouette)
        return silhouette unless color_layer.alpha?

        color_alpha = color_layer.channel(Magick::AlphaChannel)
        color_alpha.composite(silhouette, 0, 0, Magick::MultiplyCompositeOp)
      end
    end
  end
end
