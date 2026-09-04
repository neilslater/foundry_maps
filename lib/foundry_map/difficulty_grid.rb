# frozen_string_literal: true

module FoundryMap
  # Immutable Boolean grid reduced from block means in a continuous raster mask.
  class DifficultyGrid
    # @return [Integer] number of grid columns
    attr_reader :width

    # @return [Integer] number of grid rows
    attr_reader :height

    # Reduce a mask into row-major difficult-terrain cells.
    # @param mask [FoundryMap::RasterMask] continuous source mask
    # @param block_width [Integer] source pixels per grid column
    # @param block_height [Integer] source pixels per grid row
    # @param threshold [Numeric] strict normalized block-mean threshold
    # @return [FoundryMap::DifficultyGrid]
    def self.reduce(mask:, block_width:, block_height:, threshold:)
      raise ArgumentError, 'mask must be a FoundryMap::RasterMask' unless mask.is_a?(RasterMask)

      validate_block_dimension!(block_width, 'block_width')
      validate_block_dimension!(block_height, 'block_height')
      normalized_threshold = validate_threshold!(threshold)
      unless (mask.width % block_width).zero? && (mask.height % block_height).zero?
        raise ArgumentError, 'mask dimensions must be divisible by block dimensions'
      end

      new(build_rows(mask, block_width, block_height, normalized_threshold))
    end

    # Test a grid coordinate.
    # @param x_coordinate [Integer] zero-based grid column
    # @param y_coordinate [Integer] zero-based grid row
    # @return [Boolean]
    # @raise [IndexError] when the coordinate is outside the grid
    def difficult?(x_coordinate, y_coordinate)
      validate_coordinates!(x_coordinate, y_coordinate)
      @rows[y_coordinate][x_coordinate]
    end

    # Return an independently owned row-major Boolean array.
    # @return [Array<Array<Boolean>>] rows indexed as +rows[y][x]+
    def to_a = @rows.map(&:dup)

    def initialize(rows)
      @rows = rows.map { |row| row.dup.freeze }.freeze
      @height = @rows.length
      @width = @rows.first.length
      freeze
    end

    class << self
      private

      def validate_block_dimension!(value, name)
        return if value.is_a?(Integer) && value.positive?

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

      def build_rows(mask, block_width, block_height, threshold)
        samples = mask.__send__(:intensity_samples)
        row_count = mask.height / block_height
        column_count = mask.width / block_width
        block_dimensions = [block_width, block_height]
        Array.new(row_count) do |grid_y|
          Array.new(column_count) do |grid_x|
            difficult_block?(samples, mask.width, [grid_x, grid_y], block_dimensions, threshold)
          end
        end
      end

      def difficult_block?(samples, source_width, grid_position, block_dimensions, threshold)
        grid_x, grid_y = grid_position
        block_width, block_height = block_dimensions
        source_y = grid_y * block_height
        source_x = grid_x * block_width
        sum = block_height.times.sum do |row_offset|
          start = ((source_y + row_offset) * source_width) + source_x
          samples.slice(start, block_width).sum
        end
        mean = sum.to_f / (block_width * block_height)
        (mean / Magick::QuantumRange) > threshold
      end
    end

    private_class_method :new

    private

    def validate_coordinates!(x_coordinate, y_coordinate)
      valid = x_coordinate.is_a?(Integer) && y_coordinate.is_a?(Integer) &&
              x_coordinate.between?(0, width - 1) && y_coordinate.between?(0, height - 1)
      return if valid

      raise IndexError,
            "grid coordinate [#{x_coordinate.inspect}, #{y_coordinate.inspect}] is outside #{width}x#{height}"
    end
  end
end
