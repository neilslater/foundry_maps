# frozen_string_literal: true

module FoundryMap
  # Overlap and maximum-composition operations for RasterMask.
  class RasterMask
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
      @image.import_pixels(0, 0, width, height, 'I', destination_samples)
      self
    end

    private

    def validate_candidate!(candidate)
      return if candidate.is_a?(self.class)

      raise ArgumentError, 'candidate must be a FoundryMap::RasterMask'
    end

    def validate_offset!(offset)
      return offset if offset.is_a?(Array) && offset.length == 2 && offset.all?(Integer)

      raise ArgumentError, 'offset must be [Integer, Integer]'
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
  end
end
