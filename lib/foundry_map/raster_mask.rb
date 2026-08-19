# frozen_string_literal: true

module FoundryMap
  # Same-resolution greyscale raster values for collision and continuous mask algebra.
  class RasterMask # rubocop:disable Metrics/ClassLength
    # Raster coordinates conventionally use x and y.
    # rubocop:disable Naming/MethodParameterName
    DEFAULT_THRESHOLD = 0.5 # Inclusive default occupancy threshold.

    # @return [Integer] mask width in pixels
    attr_reader :width

    # @return [Integer] mask height in pixels
    attr_reader :height

    # Create an opaque black zero-valued mask.
    # @param width [Integer] positive pixel width
    # @param height [Integer] positive pixel height
    # @return [FoundryMap::RasterMask]
    def self.blank(width:, height:)
      validate_dimension!(width, "width")
      validate_dimension!(height, "height")
      image = Magick::Image.new(width, height) { |canvas| canvas.background_color = "black" }
      image.colorspace = Magick::GRAYColorspace
      new(image)
    end

    # @param source [FoundryMap::Graphic, Magick::Image] greyscale image source
    # @raise [ArgumentError] if the source is unsupported, empty, or not greyscale
    def initialize(source)
      image = coerce_image(source)
      self.class.__send__(:validate_dimension!, image.columns, "width")
      self.class.__send__(:validate_dimension!, image.rows, "height")
      raise ArgumentError, "source must use Magick::GRAYColorspace" unless image.colorspace == Magick::GRAYColorspace

      @image = image.copy
      @width = @image.columns
      @height = @image.rows
    end

    # Read normalized greyscale intensity.
    # @param x [Integer] zero-based horizontal pixel
    # @param y [Integer] zero-based vertical pixel
    # @return [Float] normalized intensity in +0.0..1.0+
    # @raise [IndexError] if the coordinates lie outside the mask
    def value_at(x, y)
      quantum_at(x, y).to_f / Magick::QuantumRange
    end

    # Test whether a pixel meets an inclusive occupancy threshold.
    # @param x [Integer] zero-based horizontal pixel
    # @param y [Integer] zero-based vertical pixel
    # @param threshold [Numeric] finite normalized threshold
    # @return [Boolean]
    def occupied?(x, y, threshold: DEFAULT_THRESHOLD)
      value_at(x, y) >= self.class.__send__(:validate_threshold!, threshold)
    end

    # Test occupied-pixel overlap with a candidate at an integer top-left offset.
    #
    # Candidate pixels outside this mask are clipped.
    # @param candidate [FoundryMap::RasterMask] asset-local candidate mask
    # @param offset [Array(Integer, Integer)] candidate top-left destination coordinate
    # @param threshold [Numeric] inclusive occupancy threshold
    # @return [Boolean]
    def overlaps?(candidate, offset:, threshold: DEFAULT_THRESHOLD)
      validate_candidate!(candidate)
      x_offset, y_offset = validate_offset!(offset)
      normalized_threshold = self.class.__send__(:validate_threshold!, threshold)
      each_clipped_pixel(candidate, x_offset, y_offset).any? do |destination_x, destination_y, candidate_x, candidate_y|
        occupied?(destination_x, destination_y, threshold: normalized_threshold) &&
          candidate.occupied?(candidate_x, candidate_y, threshold: normalized_threshold)
      end
    end

    # Return a new mask containing the per-pixel maximum with a clipped candidate.
    # @param candidate [FoundryMap::RasterMask] asset-local candidate mask
    # @param offset [Array(Integer, Integer)] candidate top-left destination coordinate
    # @return [FoundryMap::RasterMask] independently owned maximum-composed mask
    def maximum(candidate, offset:)
      self.class.new(@image).tap { |copy| copy.maximum!(candidate, offset:) }
    end

    # Mutate this mask with the per-pixel maximum of a clipped candidate.
    # @param candidate [FoundryMap::RasterMask] asset-local candidate mask
    # @param offset [Array(Integer, Integer)] candidate top-left destination coordinate
    # @return [self]
    def maximum!(candidate, offset:)
      validate_candidate!(candidate)
      x_offset, y_offset = validate_offset!(offset)
      destination_samples = intensity_samples
      candidate_samples = candidate.__send__(:intensity_samples)
      compose_maximum_samples!(destination_samples, candidate_samples, candidate, x_offset, y_offset)
      @image.import_pixels(0, 0, width, height, "I", destination_samples)
      self
    end

    class << self
      private

      def validate_dimension!(value, name)
        return value if value.is_a?(Integer) && value.positive?

        raise ArgumentError, "#{name} must be a positive Integer"
      end

      def validate_threshold!(threshold)
        unless threshold.is_a?(Numeric) && !threshold.is_a?(Complex)
          raise ArgumentError, "threshold must be a finite number in 0.0..1.0"
        end

        value = threshold.to_f
        return value if value.finite? && value.between?(0.0, 1.0)

        raise ArgumentError, "threshold must be a finite number in 0.0..1.0"
      end
    end

    private

    def coerce_image(source)
      case source
      when Graphic then source.image
      when Magick::Image then source
      else
        raise ArgumentError, "source must be a FoundryMap::Graphic or Magick::Image"
      end
    end

    def validate_candidate!(candidate)
      return if candidate.is_a?(self.class)

      raise ArgumentError, "candidate must be a FoundryMap::RasterMask"
    end

    def validate_offset!(offset)
      return offset if offset.is_a?(Array) && offset.length == 2 && offset.all?(Integer)

      raise ArgumentError, "offset must be [Integer, Integer]"
    end

    def validate_coordinates!(x, y)
      return if x.is_a?(Integer) && y.is_a?(Integer) && x.between?(0, width - 1) && y.between?(0, height - 1)

      raise IndexError, "mask coordinate [#{x.inspect}, #{y.inspect}] is outside #{width}x#{height}"
    end

    def quantum_at(x, y)
      validate_coordinates!(x, y)
      @image.export_pixels(x, y, 1, 1, "I").first
    end

    def intensity_samples
      @image.export_pixels(0, 0, width, height, "I")
    end

    def compose_maximum_samples!(destination_samples, candidate_samples, candidate, x_offset, y_offset)
      each_clipped_pixel(candidate, x_offset, y_offset) do |destination_x, destination_y, candidate_x, candidate_y|
        destination_index = (destination_y * width) + destination_x
        candidate_index = (candidate_y * candidate.width) + candidate_x
        destination_samples[destination_index] = [destination_samples[destination_index],
                                                  candidate_samples[candidate_index]].max
      end
    end

    def each_clipped_pixel(candidate, x_offset, y_offset)
      return enum_for(__method__, candidate, x_offset, y_offset) unless block_given?

      ranges = clipped_ranges(candidate, x_offset, y_offset)
      return unless ranges

      x_range, y_range = ranges
      y_range.each do |destination_y|
        x_range.each do |destination_x|
          yield destination_x, destination_y, destination_x - x_offset, destination_y - y_offset
        end
      end
    end

    def clipped_ranges(candidate, x_offset, y_offset)
      start_x = [x_offset, 0].max
      start_y = [y_offset, 0].max
      end_x = [x_offset + candidate.width, width].min
      end_y = [y_offset + candidate.height, height].min
      return if start_x >= end_x || start_y >= end_y

      [(start_x...end_x), (start_y...end_y)]
    end
    # rubocop:enable Naming/MethodParameterName
  end
end
