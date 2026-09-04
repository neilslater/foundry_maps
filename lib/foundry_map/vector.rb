# frozen_string_literal: true

module FoundryMap
  # Minimal 2D vector with light coercion and a few conveniences.
  class Vector
    # @return [Float] horizontal component
    attr_reader :x

    # @return [Float] vertical component
    attr_reader :y

    DEGREES_TO_RADIANS = Math::PI / 180.0 # Conversion factor used by {#rotate}.

    # @param x_component [Numeric] horizontal component
    # @param y_component [Numeric] vertical component
    # @return [FoundryMap::Vector]
    def initialize(x_component = 0.0, y_component = 0.0)
      @x = x_component.to_f
      @y = y_component.to_f
      freeze
    end

    # Convenience constructors / coercions
    # @return [FoundryMap::Vector] vector at the origin
    def self.zero = new(0, 0)

    # Accepts Vector, [x, y], { x:, y: }, or two numerics
    # @param value [FoundryMap::Vector, Array(Numeric, Numeric), Hash, Numeric] value to coerce
    # @param y_value [Numeric, Symbol] optional y value when coercing from two numerics
    # @return [FoundryMap::Vector]
    def self.coerce(value, y_value = :__absent__)
      case value
      when self then value
      when Array
        x, y = value
        new(x || 0, y || 0)
      when Hash then new(value.fetch(:x, 0), value.fetch(:y, 0))
      else
        return new(value, y_value) unless y_value.equal?(:__absent__)

        new(0, 0)
      end
    end

    # Supports Ruby numeric coercion for scalar-left arithmetic.
    # @param other [Numeric, Object] left-hand operand
    # @return [Array(Numeric, FoundryMap::Vector), Array(Object, FoundryMap::Vector)]
    def coerce(other)
      return [self.class.new(other, other), self] if other.is_a?(Numeric)

      [other, self]
    end

    # Basic ops (return new vectors)
    # @param other [FoundryMap::Vector, Array(Numeric, Numeric), Hash] vector-like value to add
    # @return [FoundryMap::Vector]
    def +(other)
      other_vector = self.class.coerce(other)
      self.class.new(x + other_vector.x, y + other_vector.y)
    end

    # @param other [FoundryMap::Vector, Array(Numeric, Numeric), Hash] vector-like value to subtract
    # @return [FoundryMap::Vector]
    def -(other)
      other_vector = self.class.coerce(other)
      self.class.new(x - other_vector.x, y - other_vector.y)
    end

    # @param other [Numeric, FoundryMap::Vector, Array(Numeric, Numeric), Hash] scalar or vector-like value
    # @return [FoundryMap::Vector]
    def *(other)
      return self.class.new(x * other, y * other) if other.is_a?(Numeric) # scalar multiply

      elementwise_mul(other)
    end

    # Divide both components by a finite, non-zero scalar.
    # @param other [Numeric] divisor
    # @return [FoundryMap::Vector] divided vector
    # @raise [ArgumentError] if the scalar is zero or non-finite
    def /(other)
      divisor = finite_scalar(other, 'scalar')
      raise ArgumentError, 'scalar must not be zero' if divisor.zero?

      finite_vector!
      self.class.new(x / divisor, y / divisor)
    end

    # Calculate the Euclidean magnitude.
    # @return [Float] vector length
    # @raise [ArgumentError] if either component is non-finite
    def magnitude
      finite_vector!
      Math.hypot(x, y)
    end

    # Calculate the dot product with a vector-like value.
    # @param other [FoundryMap::Vector, Array(Numeric, Numeric), Hash] other vector
    # @return [Float] dot product
    # @raise [ArgumentError] if any component is non-finite
    def dot(other)
      other_vector = finite_coerced_vector(other)
      finite_vector!
      (x * other_vector.x) + (y * other_vector.y)
    end

    # Return a unit vector in the same direction.
    # @return [FoundryMap::Vector] normalized vector
    # @raise [ArgumentError] if this is a zero-length or non-finite vector
    def normalized
      length = magnitude
      raise ArgumentError, 'cannot normalize a zero-length vector' if length.zero?

      self / length
    end

    # Return the counter-clockwise Cartesian perpendicular, +[-y, x]+.
    # @return [FoundryMap::Vector] perpendicular vector
    # @raise [ArgumentError] if either component is non-finite
    def perpendicular
      finite_vector!
      self.class.new(-y, x)
    end

    # Calculate Euclidean distance to a vector-like point.
    # @param other [FoundryMap::Vector, Array(Numeric, Numeric), Hash] destination point
    # @return [Float] point-to-point distance
    # @raise [ArgumentError] if any component is non-finite
    def distance_to(other)
      other_vector = finite_coerced_vector(other)
      finite_vector!
      Math.hypot(x - other_vector.x, y - other_vector.y)
    end

    # Useful helpers
    # @return [Array(Float, Float)]
    def to_a = [x, y]

    # @return [Hash{Symbol => Float}]
    def to_h = { x: x, y: y }

    # @param other [Object] value to compare
    # @return [Boolean]
    def ==(other)
      other_vector = self.class.coerce(other)
      x == other_vector.x && y == other_vector.y
    rescue StandardError
      false
    end

    alias eql? ==

    # @return [Integer]
    def hash
      [x, y].hash
    end

    # @return [FoundryMap::Vector] vector with rounded components
    def round
      self.class.new(x.round, y.round)
    end

    # @param degrees [Numeric] counter-clockwise rotation in degrees
    # @return [FoundryMap::Vector] rotated vector
    def rotate(degrees)
      rad = degrees.to_f * DEGREES_TO_RADIANS
      cos = Math.cos(rad)
      sin = Math.sin(rad)

      self.class.new((x * cos) - (y * sin), (x * sin) + (y * cos))
    end
  end
end

require_relative 'vector/validation'
