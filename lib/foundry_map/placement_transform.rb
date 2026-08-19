# frozen_string_literal: true

module FoundryMap
  # Aligns asset-local points to image/Foundry coordinates around a shared anchor.
  class PlacementTransform
    # @param anchor [FoundryMap::Vector, Array, Hash] asset-local logical anchor
    # @param destination [FoundryMap::Vector, Array, Hash] destination for the anchor
    # @param rotation_degrees [Numeric] visual counter-clockwise image-space rotation
    # @raise [ArgumentError] when a point shape or finite numeric value is invalid
    def initialize(anchor:, destination:, rotation_degrees:)
      @anchor = coerce_point(anchor, "anchor")
      @destination = coerce_point(destination, "destination")
      @rotation_degrees = finite_number(rotation_degrees, "rotation_degrees")
      freeze
    end

    # Transform an asset-local point into destination coordinates.
    # @param point [FoundryMap::Vector, Array, Hash] local point
    # @return [FoundryMap::Vector] transformed point
    def apply(point)
      local_point = coerce_point(point, "point")
      @destination + (local_point - @anchor).rotate(-@rotation_degrees)
    end

    private

    def coerce_point(value, name)
      components = point_components(value)
      unless components&.all? { |component| finite_numeric?(component) }
        raise ArgumentError, "#{name} must be a finite Vector, [x, y], or hash with x and y"
      end

      Vector.new(*components)
    end

    def point_components(value)
      case value
      when Vector then [value.x, value.y]
      when Array then value if value.length == 2
      when Hash then hash_components(value)
      end
    end

    def hash_components(hash)
      x_present = hash.key?(:x) || hash.key?("x")
      y_present = hash.key?(:y) || hash.key?("y")
      return unless x_present && y_present

      [hash.key?(:x) ? hash[:x] : hash["x"], hash.key?(:y) ? hash[:y] : hash["y"]]
    end

    def finite_number(value, name)
      raise ArgumentError, "#{name} must be a finite number" unless finite_numeric?(value)

      value.to_f
    end

    def finite_numeric?(value)
      value.is_a?(Numeric) && !value.is_a?(Complex) && value.to_f.finite?
    rescue RangeError
      false
    end
  end
end
