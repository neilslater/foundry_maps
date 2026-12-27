# frozen_string_literal: true

require 'rmagick'

module FoundryMap
  class Graphic
    # Implementation of rotate and rotate! methods.
    module Rotate
      # Non-mutating. Returns a new Graphic with the image rotated by +degrees+.
      # Rotation is counter-clockwise; the result keeps the original width/height,
      # clipping overflow and filling new areas with transparency.
      #
      # @param degrees [Numeric] rotation in degrees (CCW)
      # @return [FoundryMap::Graphic]
      def rotate(degrees)
        self.class.new(rotated_image(image, degrees))
      end

      # Mutating version. Replaces @image and returns self.
      #
      # @param degrees [Numeric] rotation in degrees (CCW)
      # @return [self]
      def rotate!(degrees)
        @image = rotated_image(image, degrees)
        self
      end

      private

      # Build a rotated image the same size as the original:
      # - rotate the source (transparent background)
      # - composite it centered onto a transparent canvas of the original size
      def rotated_image(src_img, degrees)
        src = src_img.copy
        # Set initializes missing alpha to opaque while preserving existing transparency.
        src.alpha(Magick::SetAlphaChannel)
        src.background_color = 'transparent'
        # Negative to make it CCW
        rotated = src.rotate(-degrees.to_f)

        rotated_on_new_canvas(src_img, rotated)
      end

      def rotated_on_new_canvas(src_img, rotated)
        w = src_img.columns
        h = src_img.rows

        # Canvas with original dimensions, transparent background
        canvas = Magick::Image.new(w, h) { |im| im.background_color = 'transparent' }
        canvas.alpha(Magick::ActivateAlphaChannel)

        # Center the rotated image on the canvas; clipping occurs automatically
        dx = ((w - rotated.columns) / 2.0).round
        dy = ((h - rotated.rows) / 2.0).round

        canvas.composite(rotated, dx, dy, Magick::OverCompositeOp)
      end
    end
  end
end
