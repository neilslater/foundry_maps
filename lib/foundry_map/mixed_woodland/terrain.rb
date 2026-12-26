# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Irregular feathered joins keep the repeating tile from forming a visible grid.
    class Mosaic
      # Two noise planes break up the seams at different scales.
      def initialize(large, small)
        @large = large
        @small = small
      end

      # Select four seeded origins and blend their overlapping edges.
      def windows(random, tile)
        canvas = Magick::Image.new(4000, 4000)
        [[0, 0, 0], [1750, 0, 90], [0, 1750, 270], [1750, 1750, 180]].each do |x, y, angle|
          layer = tile.window(x: random.rand(2400), y: random.rand(2400), width: 2250, height: 2250).image
          join(layer, angle, x, y) unless angle.zero?
          canvas.composite!(layer, x, y, Magick::OverCompositeOp)
          layer.destroy!
        end
        canvas
      end

      private

      def join(layer, angle, left, top)
        layer.rotate!(angle)
        layer.alpha(Magick::ActivateAlphaChannel)
        layer.import_pixels(0, 0, 2250, 2250, 'A', seam(left, top), Magick::CharPixel)
      end

      def seam(left, top)
        alpha = "\xff".b * (2250**2)
        2250.times do |row|
          limit = top.positive? && row < 500 ? 2250 : [left, 500].min
          limit.times do |col|
            alpha.setbyte((row * 2250) + col, opacity(left, top, row, col))
          end
        end
        alpha
      end

      def opacity(left, top, row, col)
        shift = jitter(((top + row) * 4000) + left + col)
        (255 * fade(left, col, shift) * fade(top, row, shift)).round
      end

      def jitter(index)
        ((@large.getbyte(index) - 128) * 0.80) + ((@small.getbyte(index) - 128) * 0.41)
      end

      def fade(offset, pos, shift)
        return 1 if offset.zero?

        t = (0.5 + ((pos - 250 + shift) / 170.0)).clamp(0, 1)
        t * t * (3 - (2 * t))
      end
    end

    # Seeded ground windows, worn track and grass. None of these cosmetic
    # fields can modify the reserved route or placement masks.
    class Terrain
      # Use prepared textures and the path's continuous depth field.
      def initialize(config, materials, layout)
        @config = config
        @materials = materials
        @layout = layout
      end

      # Build the full-size surface in drawing order.
      def paint(exposure)
        floor = mosaic
        wear(floor) unless @layout.depth.empty?
        grass(floor, exposure) if @materials.grass['coverage'].positive?
        floor
      end

      private

      def field(label, scale)
        random = @config.random("texture/#{label}")
        side = (4000 / scale) + 1
        noise = Array.new(side * side) { random.rand(256) }.pack('C*')
        enlarge(noise, side, Magick::CubicFilter)
      end

      def enlarge(bytes, side = 1000, filter = Magick::TriangleFilter)
        big = Raster.gray(side, bytes).resize(4000, 4000, filter)
        Raster.bytes(big)
      ensure
        big&.destroy!
      end

      def mosaic
        joins = Mosaic.new(field('joins/large', 125), field('joins/small', 27))
        random = @config.random('texture/quadrants')
        joins.windows(random, TexturePlane.new(tile: @materials.ground))
      end

      def reference(floor, step)
        side = (4000.0 / step).round
        low = floor.resize(side, side, Magick::TriangleFilter)
        high = low.resize(4000, 4000, Magick::CubicFilter)
        Raster.bytes(high, 'RGB')
      ensure
        low&.destroy!
        high&.destroy!
      end

      def wear(floor)
        inputs = [Raster.bytes(floor, 'RGB'), reference(floor, 3.5), reference(floor, 24),
                  path_texture, enlarge(@layout.depth), enlarge(@layout.detail)]
        [4, 13, 44, 136].each { |scale| inputs << field("wear/#{scale}", scale) }
        pixels = Native.wear(inputs, [@materials.fraction, @materials.shift])
        # Retire the ten private byte planes before allocating the grass fields.
        inputs.each(&:clear)
        floor.import_pixels(0, 0, 4000, 4000, 'RGB', pixels, Magick::CharPixel)
      end

      def path_texture
        tile = TexturePlane.new(tile: @materials.path)
        image = tile.window(x: 0, y: 0, width: 4000, height: 4000).image
        Raster.bytes(image, 'RGB')
      ensure
        image&.destroy!
      end

      def grass(floor, exposure)
        pixels = grass_pixels(exposure)
        # Composite in bands. The halo keeps the blur continuous across boundaries
        # without retaining several full-size HDRI layers at the same time.
        0.step(3999, 250) { |top| grass_band(floor, pixels, top) }
      end

      def grass_band(floor, pixels, top)
        first = [top - 6, 0].max
        height = [top + 256, 4000].min - first
        soft = blur_band(pixels, first, height)
        soft.crop!(0, top - first, 4000, 250, true)
        floor.composite!(soft, 0, top, Magick::OverCompositeOp)
        soft.destroy!
      end

      def blur_band(pixels, first, height)
        layer = Raster.canvas(4000, height)
        layer.import_pixels(0, 0, 4000, height, 'RGBA', pixels.byteslice(first * 16_000, height * 16_000),
                            Magick::CharPixel)
        soft = layer.blur_image(0, 0.56)
        soft.import_pixels(0, 0, 4000, height, 'A', Raster.bytes(layer, 'A'), Magick::CharPixel)
        layer.destroy!
        soft
      end

      def grass_pixels(exposure)
        path = Raster.gray(800, @layout.corridor)
        path.virtual_pixel_method = Magick::EdgeVirtualPixelMethod
        fields = [exposure, @layout.corridor, Raster.bytes(path.blur_image(0, 7))]
        settings = @materials.grass
        Native.grass(@config.random('grass').rand(2**32), fields,
                     [settings.fetch('light_preference', 0), settings['coverage']])
      end
    end
  end
end
