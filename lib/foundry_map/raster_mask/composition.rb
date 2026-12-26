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
      region = window(candidate, x_offset, y_offset)
      return false unless region

      left, right = samples(region, candidate, x_offset, y_offset)
      left.each_index.any? do |index|
        left[index].fdiv(Magick::QuantumRange) >= normalized_threshold &&
          right[index].fdiv(Magick::QuantumRange) >= normalized_threshold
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
      region = window(candidate, x_offset, y_offset)
      return self unless region

      left, right = samples(region, candidate, x_offset, y_offset)
      right.each_with_index { |v, i| left[i] = v if v > left[i] }
      @image.import_pixels(*region, 'I', left)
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

    # Read only the clipped overlap. Dense scenes place hundreds of small masks
    # and a full-canvas copy for each candidate is prohibitively expensive.
    def samples(region, candidate, x_offset, y_offset)
      left, top, columns, rows = region
      [@image.export_pixels(*region, 'I'),
       candidate.__send__(:region_samples, left - x_offset, top - y_offset, columns, rows)]
    end

    def region_samples(*region) = @image.export_pixels(*region, 'I')

    def window(candidate, x_offset, y_offset)
      start_x = [x_offset, 0].max
      start_y = [y_offset, 0].max
      end_x = [x_offset + candidate.width, width].min
      end_y = [y_offset + candidate.height, height].min
      return if start_x >= end_x || start_y >= end_y

      [start_x, start_y, end_x - start_x, end_y - start_y]
    end
  end
end
