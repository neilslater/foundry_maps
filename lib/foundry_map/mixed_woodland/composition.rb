# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Zero-offset silhouette shadows. Work at reduced resolution for broad
    # blurs, retaining the native origin and full five-sigma support.
    class Shadow
      # Resolve biome style once per instance.
      def initialize(settings, width)
        @settings = settings
        @spread = distance('spread', width)
        @sigma = distance('sigma', width)
        @factor = if width >= 5
                    4
                  else
                    (width >= 3 ? 2 : 1)
                  end
        @pad = (@spread + (5 * @sigma)).ceil + 1
      end

      # Align the shadow to the transformed art or explicit mask.
      def draw(canvas, image, channel, left, top)
        box = image.bounding_box
        source = framed(image, box)
        cast = cast_shadow(source, channel)
        canvas.composite!(cast, left + box.x - @pad, top + box.y - @pad, Magick::OverCompositeOp)
        cast.destroy!
        source.destroy!
      end

      private

      def framed(image, box)
        source = Raster.canvas(dimension(box.width), dimension(box.height))
        source.composite!(image, @pad - box.x, @pad - box.y, Magick::OverCompositeOp)
      end

      def dimension(span)
        length = span + (2 * @pad)
        length + (-length % @factor)
      end

      def distance(name, width)
        [@settings.fetch("#{name}_fraction") * width, @settings.fetch("minimum_#{name}_squares")].max * 100
      end

      def parameters
        { color: @settings['color'], opacity: @settings['opacity'] * 100,
          spread: @spread.fdiv(@factor), blur: @sigma.fdiv(@factor) }
      end

      def reduced(source)
        source.resize(source.columns / @factor, source.rows / @factor, Magick::BoxFilter)
      end

      def cast_shadow(source, channel)
        small = reduced(source)
        mask = small.channel(channel)
        mask.alpha(Magick::DeactivateAlphaChannel) if mask.alpha?
        shadow = Graphic.new(small, clone: false).shadow_layer(**parameters, mask: mask)
        shadow.image.resize(source.columns, source.rows, Magick::TriangleFilter)
      ensure
        small&.destroy!
        mask&.destroy!
        shadow&.image&.destroy!
      end
    end

    # Render a single gridless illustration and a separate lossless marker layer.
    class Composition
      # Prepare mechanical data independently of draw order.
      def initialize(planting, materials)
        @objects = planting.objects
        @materials = materials
      end

      # Transform only the authored difficulty layers, including fractional coverage.
      def grid
        mask = RasterMask.blank(width: 400, height: 400)
        @objects.each do |item|
          source = item.asset.difficulty
          next unless source

          image, left, top = Raster.rotate(source, item.asset.anchor, item.angle, scale: 10,
                                                                                  destination: [item.x, item.y])
          mask.maximum!(RasterMask.new(image), offset: [left, top])
          image.destroy!
        end
        DifficultyGrid.reduce(mask:, block_width: 10, block_height: 10, threshold: 0.5).to_a
      end

      # Paint each contact shadow immediately below its object.
      def draw(floor)
        @objects.sort_by { |item| [item.layer, -item.ordinal] }.each do |item|
          image, left, top = item.rotate(item.asset.image)
          shadow(floor, item, image, left, top)
          floor.composite!(image, left, top, Magick::OverCompositeOp)
          image.destroy!
        end
        trunks(floor)
        floor
      end

      # One full-opacity marker per difficult square. Foundry applies tile opacity.
      def markers(grid)
        tile = Raster.canvas(4000, 4000)
        grid.each_with_index do |row, y|
          row.each_with_index do |flag, x|
            tile.composite!(@materials.marker, x * 100, y * 100, Magick::OverCompositeOp) if flag
          end
        end
        tile
      end

      private

      def shadow(floor, item, image, left, top)
        style = Shadow.new(@materials.shadow, item.asset.width)
        if item.asset.shadow
          mask = item.rotate(item.asset.shadow).first
          style.draw(floor, mask, Magick::RedChannel, left, top)
          mask.destroy!
        else
          style.draw(floor, image, Magick::AlphaChannel, left, top)
        end
      end

      def points(item)
        item.walls.flat_map { |wall| wall.c.first(2) }.map { |v| v - 0.5 }
      end

      def trunks(floor)
        blocking = @objects.select { |item| item.walls.first&.move == 20 }
        return if blocking.empty?

        pen = Magick::Draw.new
        pen.fill('#49240F')
        pen.fill_opacity(0.55)
        pen.stroke('none')
        blocking.each { |item| pen.polygon(*points(item)) }
        pen.draw(floor)
      end
    end
  end
end
