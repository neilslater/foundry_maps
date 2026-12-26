# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Local image operations at the trial's fixed pixel scales.
    module Raster
      module_function

      # Allocate a transparent layer.
      def canvas(width, height)
        Magick::Image.new(width, height) { |c| c.background_color = 'transparent' }
      end

      # Build a channel from packed eight-bit samples.
      def gray(size, bytes)
        image = Magick::Image.new(size, size)
        image.colorspace = Magick::GRAYColorspace
        image.import_pixels(0, 0, size, size, 'I', bytes, Magick::CharPixel)
        image
      end

      # Export a packed plane without a Ruby number per sample.
      def bytes(image, channel = 'I')
        image.export_pixels_to_str(0, 0, image.columns, image.rows, channel, Magick::CharPixel)
      end

      # Expand a transformed viewport and retain its signed page offset.
      def rotate(source, anchor, angle, scale: 1, destination: [0, 0])
        origin = anchor.map { |v| v.fdiv(scale) }
        target = destination.map { |v| v.fdiv(scale) }
        axes = bounds(source, origin, target, angle)
        return [source.rotate(-angle), *axes.map { |values| values.min.round }] if aligned?(angle, axes)

        resample(source, [*origin, 1.0, -angle, *target], axes, scale)
      end

      def bounds(source, origin, target, angle)
        rotation = PlacementTransform.new(anchor: origin, destination: target, rotation_degrees: angle)
        corners = [0, source.columns].product([0, source.rows])
        corners.map { |point| rotation.apply(point).to_a }.transpose
      end

      def aligned?(angle, axes)
        (angle % 90).zero? && axes.flatten.all? { |v| (v - v.round).abs < 1e-9 }
      end

      def resample(source, params, axes, scale)
        left, top, width, height = axes.map { |values| span(values) }.transpose.flatten
        viewport = format('%<w>dx%<h>d%<x>+d%<y>+d', w: width, h: height, x: left, y: top)
        result = distort(source, params, viewport, scale)
        clamp_mask(result) if scale == 10
        [result, left, top]
      end

      def span(values)
        start = values.min.floor - 4
        [start, values.max.ceil + 4 - start]
      end

      def distort(source, params, viewport, scale)
        tmp = source.copy
        tmp.page = Magick::Rectangle.new(0, 0, 0, 0)
        tmp.virtual_pixel_method = source.alpha? ? Magick::TransparentVirtualPixelMethod : Magick::BlackVirtualPixelMethod
        tmp.filter = scale == 10 ? Magick::RobidouxFilter : Magick::PointFilter
        tmp.pixel_interpolation_method = Magick::BilinearInterpolatePixel unless scale == 10
        tmp.distort(Magick::ScaleRotateTranslateDistortion, params, true) { |o| o.define('distort:viewport', viewport) }
      ensure
        tmp&.destroy!
      end

      def clamp_mask(image)
        samples = image.export_pixels(0, 0, image.columns, image.rows, 'I')
        samples.map! { |v| v.clamp(0, Magick::QuantumRange) }
        image.import_pixels(0, 0, image.columns, image.rows, 'I', samples)
      end

      private_class_method :bounds, :aligned?, :resample, :distort, :span, :clamp_mask
    end
  end
end
