# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Decode staged files so a broken encoder cannot replace an existing Scene.
    class Output
      # Unique private staging paths and stable generation record.
      def initialize(paths, record)
        @paths = paths
        @record = record
      end

      # Write the background and, when requested, the independent marker overlay.
      def render(composition, floor)
        @record[:phase] = 'composition'
        grid = @record[:difficulty] = composition.grid
        image(:image, composition.draw(floor))
        image(:difficulty_image, composition.markers(grid)) if @paths[:difficulty_image]
      end

      # Publish the exact Scene with separately addressed media.
      def documents(planting)
        walls = planting.objects.flat_map(&:walls)
        @record[:phase] = 'scene'
        scene = FoundryV12::Woodland.scene(@record[:config]['scene_name'], walls, @record[:background_src],
                                           @record[:difficulty_src])
        json(:scene, scene)
        @record.merge!(status: 'success', wall_count: walls.size, phase: 'complete')
        json(:metadata, @record) if @paths[:metadata]
      end

      private

      def json(key, value)
        file = @paths.fetch(key)
        data = JSON.generate(value)
        File.binwrite(file, data)
        raise Error, "Invalid #{file}" unless JSON.parse(File.binread(file)) == JSON.parse(data)
      end

      def image(key, source)
        path = @paths.fetch(key)
        bytes = encode(source, key == :difficulty_image)
        File.binwrite(path, bytes)
        decoded = Magick::Image.from_blob(File.binread(path)).first
        validate(decoded, key)
        @record[key] = { bytes: bytes.bytesize, sha256: Digest::SHA256.hexdigest(bytes) }
      ensure
        source.destroy!
        decoded&.destroy!
      end

      def encode(source, lossless)
        source.strip!
        source.to_blob do |settings|
          settings.format = 'WEBP'
          settings.quality = lossless ? 100 : 80
          settings.depth = 8
          settings.define('webp', 'lossless', 'true') if lossless
        end
      end

      def validate(decoded, key)
        raise Error, 'invalid WebP' unless decoded.format == 'WEBP' && [decoded.columns, decoded.rows] == [4000, 4000]
        raise Error, 'missing tile alpha' if key == :difficulty_image && !decoded.alpha?
      end
    end
  end
end
