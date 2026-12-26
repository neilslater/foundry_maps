# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # A candidate keeps the same oriented masks throughout its five trials.
    class Candidate
      # Local placements and identity, independent of output crop.
      attr_reader :asset, :angle, :masks

      # Rotate local layers just once per request.
      def initialize(asset, angle)
        @asset = asset
        @angle = angle
        cache = {}
        @masks = asset.masks.transform_values { |source| cache[source] ||= mask(source) }
      end

      # Integer placement resolution offset.
      def offset(col, row) = [col + @left, row + @top]

      # Round at the v12 wall boundary, retaining all off-canvas segments.
      def walls(col, row)
        transform = PlacementTransform.new(anchor: asset.anchor, destination: [col * 5, row * 5],
                                           rotation_degrees: angle)
        transform_walls(transform)
      end

      private

      def transform_walls(transform)
        asset.walls.map do |wall|
          coords = wall['c'].each_slice(2).flat_map { |point| transform.apply(point).to_a.map(&:round) }
          WallSegment.new(wall.merge('c' => coords))
        end
      end

      def mask(source)
        image, @left, @top = Raster.rotate(source, asset.anchor, angle, scale: 5)
        RasterMask.new(image)
      ensure
        image&.destroy!
      end
    end

    # A placement's support data stays with it when compositing order changes.
    Placed = Data.define(:asset, :layer, :ordinal, :slot, :attempt, :x, :y, :angle, :walls) do
      # Compact, replayable placement data.
      def record
        { id: asset.id, ordinal:, slot:, attempt:, x:, y:, angle: }
      end

      # Rotate a visible or supporting source about the asset pivot.
      def rotate(source)
        image, left, top = Raster.rotate(source, asset.anchor, angle)
        [image, x + left, y + top]
      end
    end

    # Independent random streams for one type in authored placement order.
    class Requests
      # Set up seeded variant choice, positions and shade preference.
      def initialize(config, type, assets)
        @variants = type['variants'].map { |v| assets.fetch(v['id']) }
        @preference = type.fetch('light_preference', 0)
        @choice, @site, @light = %w[asset position exposure].map do |label|
          config.random("placement/#{type['id']}/#{label}")
        end
      end

      # Generate one oriented variant and order the candidate centres.
      def draw(exposure)
        asset = @variants.sample(random: @choice)
        candidate = Candidate.new(asset, @choice.rand * 360)
        sites = Array.new(5) { [@site.rand(800), @site.rand(800)] }
        sites = preferred(sites, exposure) if @light.rand < @preference.abs
        [candidate, sites]
      end

      private

      def preferred(sites, exposure)
        sites.each_with_index.sort_by { |(x, y), i| [-@preference * exposure.getbyte((y * 800) + x), i] }.map(&:first)
      end
    end

    # Enforce authored space claims atomically while reserving the whole path.
    class Planting
      # Successful instances, exposure bytes and per-type statistics.
      attr_reader :objects, :exposure, :counts

      # Populate the scene in declaration order.
      def initialize(config, biome, layout, logger)
        @config = config
        @biome = biome
        @logger = logger
        @evaluator = Placement::Evaluator.new(rules: biome.rules)
        @obstacles = Obstacles.new(layout.corridor)
        @layers = biome.rules.layers.to_h { |key| [key, RasterMask.blank(width: 800, height: 800)] }
        @layers['ground-claim'] = RasterMask.new(Raster.gray(800, layout.corridor))
        populate
      end

      private

      def populate
        @objects = []
        @counts = {}
        @exposure = "\xff".b * 640_000
        @biome.types.each_with_index do |type, index|
          @counts[type['id']] = fill(type)
          @exposure = Exposure.new(@casters).bytes if index == @biome.shade_end
        end
      end

      def fill(type)
        start = objects.size
        @rejected = Hash.new(0)
        target = (type['density_per_100_squares'] * 16).round
        distribute(type, target)
        (@casters ||= []).concat(objects.drop(start)) if type['casts_shade']
        report(type['id'], target, objects.size - start)
      end

      def distribute(type, target)
        @layer = @biome.render.index(type['render_layer'])
        requests = Requests.new(@config, type, @biome.assets)
        target.times { |slot| request(slot, *requests.draw(exposure)) }
      end

      def report(name, target, placed)
        @logger.info { "#{name} placed #{placed} of #{target}" }
        @logger.debug { "#{name} rejected #{@rejected.inspect}" }
        { target:, placed:, attempts: placed + @rejected.values.sum, rejected: @rejected }
      end

      def request(slot, candidate, sites)
        sites.each_with_index do |(col, row), index|
          walls = candidate.walls(col, row)
          next unless accept?(candidate, candidate.offset(col, row), walls)

          objects << Placed.new(candidate.asset, @layer, objects.length, slot, index + 1,
                                col * 5, row * 5, candidate.angle, walls)
          break
        end
      end

      def accept?(candidate, offset, walls)
        return reject?('blocking wall on path') if @obstacles.blocked?(walls)

        result = @evaluator.place!(accumulated: @layers, candidate: candidate.masks, offset:)
        return true if result.accepted?

        reject?(result.conflicts.first.pair.join(' / '))
      end

      def reject?(reason)
        @rejected[reason] += 1
        false
      end
    end
  end
end
