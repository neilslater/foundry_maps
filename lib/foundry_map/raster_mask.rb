# frozen_string_literal: true

module FoundryMap
  # Same-resolution greyscale raster values for collision and continuous mask algebra.
  class RasterMask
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
      validate_dimension!(width, 'width')
      validate_dimension!(height, 'height')
      image = Magick::Image.new(width, height) { |canvas| canvas.background_color = 'black' }
      image.colorspace = Magick::GRAYColorspace
      new(image)
    end

    # @param source [FoundryMap::Graphic, Magick::Image] greyscale image source
    # @raise [ArgumentError] if the source is unsupported, empty, or not greyscale
    def initialize(source)
      image = coerce_image(source)
      self.class.__send__(:validate_dimension!, image.columns, 'width')
      self.class.__send__(:validate_dimension!, image.rows, 'height')
      raise ArgumentError, 'source must use Magick::GRAYColorspace' unless image.colorspace == Magick::GRAYColorspace

      @image = image.copy
      @width = @image.columns
      @height = @image.rows
    end

    # Read normalized greyscale intensity.
    # @param x_coordinate [Integer] zero-based horizontal pixel
    # @param y_coordinate [Integer] zero-based vertical pixel
    # @return [Float] normalized intensity in +0.0..1.0+
    # @raise [IndexError] if the coordinates lie outside the mask
    def value_at(x_coordinate, y_coordinate)
      quantum_at(x_coordinate, y_coordinate).to_f / Magick::QuantumRange
    end

    # Test whether a pixel meets an inclusive occupancy threshold.
    # @param x_coordinate [Integer] zero-based horizontal pixel
    # @param y_coordinate [Integer] zero-based vertical pixel
    # @param threshold [Numeric] finite normalized threshold
    # @return [Boolean]
    def occupied?(x_coordinate, y_coordinate, threshold: DEFAULT_THRESHOLD)
      value_at(x_coordinate, y_coordinate) >= self.class.__send__(:validate_threshold!, threshold)
    end

    class << self
      private

      def validate_dimension!(value, name)
        return value if value.is_a?(Integer) && value.positive?

        raise ArgumentError, "#{name} must be a positive Integer"
      end

      def validate_threshold!(threshold)
        unless threshold.is_a?(Numeric) && !threshold.is_a?(Complex)
          raise ArgumentError, 'threshold must be a finite number in 0.0..1.0'
        end

        value = threshold.to_f
        return value if value.finite? && value.between?(0.0, 1.0)

        raise ArgumentError, 'threshold must be a finite number in 0.0..1.0'
      end
    end

    private

    def coerce_image(source)
      case source
      when Graphic then source.image
      when Magick::Image then source
      else
        raise ArgumentError, 'source must be a FoundryMap::Graphic or Magick::Image'
      end
    end

    def validate_coordinates!(x_coordinate, y_coordinate)
      valid = x_coordinate.is_a?(Integer) && y_coordinate.is_a?(Integer) &&
              x_coordinate.between?(0, width - 1) && y_coordinate.between?(0, height - 1)
      return if valid

      raise IndexError,
            "mask coordinate [#{x_coordinate.inspect}, #{y_coordinate.inspect}] is outside #{width}x#{height}"
    end

    def quantum_at(x_coordinate, y_coordinate)
      validate_coordinates!(x_coordinate, y_coordinate)
      @image.export_pixels(x_coordinate, y_coordinate, 1, 1, 'I').first
    end

    def intensity_samples
      @image.export_pixels(0, 0, width, height, 'I')
    end
  end
end

require_relative 'raster_mask/composition'
