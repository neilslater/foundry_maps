# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Loads checked bytes once, including resources shared by multiple variants.
    class Resources
      include Validation

      # Absolute inputs reserved against output aliases.
      attr_reader :paths, :checksums

      # Restrict references to the directory containing the manifest.
      def initialize(path)
        @root = File.dirname(File.expand_path(path))
        @paths = [File.expand_path(path)]
        @images = {}
        @checksums = {}
        raise ArgumentError, "symlinked pack or manifest #{path}" if File.symlink?(path) || File.symlink?(@root)
      end

      # Validate the image against each role, even on a cache hit.
      def image(ref, role, size = nil)
        fields(ref, %w[path sha256])
        image_data = @images[ref] ||= decode(bytes(ref))
        raise ArgumentError, "expected #{size}" if size && size != [image_data.columns, image_data.rows]

        role == :mask ? mask(image_data) : artwork(image_data, role)
        image_data
      rescue ArgumentError, Magick::ImageMagickError, SystemCallError => e
        raise ArgumentError, "#{role} #{ref.inspect} — #{e.message}. Restore the image matching the manifest."
      end

      # Read the local wall documents attached to a variant.
      def walls(ref, size)
        fields(ref, %w[path sha256])
        FoundryV12::Woodland.ring(JSON.parse(bytes(ref)), size)
      rescue JSON::ParserError, ArgumentError, SystemCallError => e
        raise ArgumentError, "walls #{ref.inspect} — #{e.message}. Restore the wall file matching the manifest."
      end

      private

      def bytes(ref)
        path = resolve(text(ref['path'], 'path'))
        @paths << path
        data = File.binread(path)
        raise ArgumentError, "checksum mismatch #{path}" unless Digest::SHA256.hexdigest(data) == ref['sha256']

        @checksums[ref['path']] = ref['sha256']
        data
      end

      def resolve(name)
        parts = name.split('/', -1)
        raise ArgumentError, 'invalid path' if parts.empty? || !parts.all? { |part| safe_name?(part) }

        path = resolve_components(parts)
        raise ArgumentError, "expected readable regular file #{path}" unless File.file?(path) && File.readable?(path)

        path
      end

      def safe_name?(part)
        /\A[\w.-]+\z/.match?(part) && !%w[. ..].include?(part)
      end

      def resolve_components(parts)
        parts.reduce(@root) do |dir, part|
          file = File.join(dir, part)
          raise ArgumentError, "symlink #{file}" if File.symlink?(file)

          file
        end
      end

      def decode(data)
        raise ArgumentError, 'expected PNG' unless data.start_with?("\x89PNG\r\n\x1A\n".b)

        Magick::Image.from_blob(data).first
      end

      def mask(image_data)
        unless image_data.colorspace == Magick::GRAYColorspace && !image_data.alpha?
          raise ArgumentError,
                'expected opaque greyscale'
        end
        raise ArgumentError, 'empty mask' unless image_data.export_pixels(0, 0, image_data.columns, image_data.rows,
                                                                          'I').max.positive?
      end

      def artwork(image_data, role)
        raise ArgumentError, 'expected sRGB' unless image_data.colorspace == Magick::SRGBColorspace
        return if role == :texture

        low, high = image_data.export_pixels(0, 0, image_data.columns, image_data.rows, 'A').minmax
        raise ArgumentError, 'expected transparent silhouette' unless image_data.alpha? && low.zero? && high.positive?
      end
    end
  end
end
