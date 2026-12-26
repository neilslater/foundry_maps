# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Diffuse sky exposure computed once from the accepted canopy.
    class Exposure
      # Average each crown in aligned 5x5 blocks before composing opacity.
      def initialize(casters)
        @opacity = Array.new(640_000, 0.0)
        casters.each { |item| add(*item.rotate(item.asset.image)) }
        @mask = Raster.gray(800, "\x00".b * 640_000)
        @mask.import_pixels(0, 0, 800, 800, 'I', @opacity.map { |v| (v * Magick::QuantumRange).round })
        @mask.virtual_pixel_method = Magick::EdgeVirtualPixelMethod
      end

      # Quantize the weighted diffuse field for placement and grass.
      def bytes
        near = blur(10)
        far = blur(28)
        factor = 255.0 / Magick::QuantumRange
        near.each_index.map { |i| (255 - (factor * ((0.6 * near[i]) + (0.4 * far[i])))).round.clamp(0, 255) }.pack('C*')
      end

      private

      def add(image, left, top)
        reduced = reduce(image, left % 5, top % 5)
        data = Raster.bytes(reduced, 'A')
        combine(data, reduced.columns, left.div(5), top.div(5))
        reduced.destroy!
        image.destroy!
      end

      def combine(data, width, left, top)
        data.each_byte.with_index do |value, index|
          next if value.zero?

          blend(left + (index % width), top + (index / width), value)
        end
      end

      def reduce(image, col, row)
        width = (image.columns + col + 4) / 5
        height = (image.rows + row + 4) / 5
        canvas = Raster.canvas(width * 5, height * 5)
        canvas.composite!(image, col, row, Magick::OverCompositeOp)
        canvas.resize(width, height, Magick::BoxFilter)
      ensure
        canvas&.destroy!
      end

      def blend(col, row, value)
        return unless row.between?(0, 799) && col.between?(0, 799)

        index = (row * 800) + col
        @opacity[index] += value.fdiv(255) * (1 - @opacity[index])
      end

      def blur(sigma)
        @mask.blur_image(0, sigma).export_pixels(0, 0, 800, 800, 'I')
      end
    end
  end
end
