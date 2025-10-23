# frozen_string_literal: true

module FoundryMap
  # Geometry helpers for rotating and offsetting pixel coordinates.
  module Geometry
    def transform(degrees: 0, offset_x: 0, offset_y: 0)
      transformed_c = rotate_and_offset(c, degrees:, offset_x:, offset_y:)
      dup = self.class.new(segment.to_h)
      dup.c = transformed_c
      dup
    end

    def transform!(degrees: 0, offset_x: 0, offset_y: 0)
      transformed_c = rotate_and_offset(c, degrees:, offset_x:, offset_y:)
      self.c = transformed_c
      self
    end

    private

    # Rotate any series of pixel coordinates around the origin, then add an offset.
    #
    # @param coords [Array<Numeric>] Flat array like [x1, y1, x2, y2, ...]
    # @param degrees [Numeric] Angle in degrees, counter-clockwise
    # @param offset_x [Numeric] X offset to add after rotation
    # @param offset_y [Numeric] Y offset to add after rotation
    # @return [Array<Integer>] Flat array of integer pixel coordinates
    #
    # @example
    #   Foundry::Geometry.rotate_and_offset([10, 0,  0, 10], 90, offset_x: 5, offset_y: -3)
    #   #=> [5, 7, -5, -3]
    #
    def rotate_and_offset(coords, degrees: 0, offset_x: 0, offset_y: 0)
      flat = Array(coords).flatten
      raise ArgumentError, "coords must contain an even number of values" if flat.length.odd?

      rad = degrees.to_f * Math::PI / 180.0
      cos = Math.cos(rad)
      sin = Math.sin(rad)

      flat.each_slice(2).flat_map do |(x, y)|
        matmul([x, y], [sin, cos], [offset_x, offset_y])
      end
    end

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
