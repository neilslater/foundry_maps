# frozen_string_literal: true

module FoundryMap
  # Geometry helpers for scaling, rotating, and offsetting pixel coordinates.
  module Geometry
    # Returns a new instance with transformed coordinates.
    # Order of operations: SCALE -> ROTATE -> OFFSET
    #
    # @param scale [Numeric] uniform scale factor applied first
    # @param degrees [Numeric] rotation in degrees, counter-clockwise
    # @param offset_x [Numeric] X translation after rotation
    # @param offset_y [Numeric] Y translation after rotation
    def transform(scale: 1.0, degrees: 0, offset_x: 0, offset_y: 0)
      transformed_c = rotate_and_offset(c, scale: scale, degrees: degrees, offset_x: offset_x, offset_y: offset_y)
      dup = self.class.new(to_h)
      dup.c = transformed_c
      dup
    end

    # In-place variant of #transform.
    # Order of operations: SCALE -> ROTATE -> OFFSET
    def transform!(scale: 1.0, degrees: 0, offset_x: 0, offset_y: 0)
      transformed_c = rotate_and_offset(c, scale: scale, degrees: degrees, offset_x: offset_x, offset_y: offset_y)
      self.c = transformed_c
      self
    end

    private

    # Rotate any series of pixel coordinates around the origin, then add an offset.
    # Scale is applied first.
    #
    # @param coords [Array<Numeric>] Flat array like [x1, y1, x2, y2, ...]
    # @param scale [Numeric] uniform scale factor applied first
    # @param degrees [Numeric] Angle in degrees, counter-clockwise
    # @param offset_x [Numeric] X offset to add after rotation
    # @param offset_y [Numeric] Y offset to add after rotation
    # @return [Array<Integer>] Flat array of integer pixel coordinates
    def rotate_and_offset(coords, scale: 1.0, degrees: 0, offset_x: 0, offset_y: 0)
      flat = Array(coords).flatten
      raise ArgumentError, "coords must contain an even number of values" if flat.length.odd?

      rad = degrees.to_f * Math::PI / 180.0
      cos = Math.cos(rad) * scale
      sin = Math.sin(rad) * scale

      flat.each_slice(2).flat_map do |(x, y)|
        matmul([x, y], [sin, cos], [offset_x, offset_y])
      end
    end

    # Helper that performs rotation and translation, then rounds to integer pixels.
    def matmul(start_xy, sin_cos, offset_xy)
      x, y = start_xy.map(&:to_f)
      sin, cos = sin_cos
      offset_x, offset_y = offset_xy

      xr = (x * cos) - (y * sin)
      yr = (x * sin) + (y * cos)
      [(xr + offset_x).round, (yr + offset_y).round]
    end
  end
end
