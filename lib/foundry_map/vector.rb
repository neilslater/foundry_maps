# frozen_string_literal: true

module FoundryMap
  # Minimal 2D vector with light coercion and a few conveniences.
  class Vector
    # It's normal for 2D vectors to have components x, y
    # rubocop:disable Naming/MethodParameterName
    # @return [Float] horizontal component
    attr_reader :x

    # @return [Float] vertical component
    attr_reader :y

    DEGREES_TO_RADIANS = Math::PI / 180.0 # Conversion factor used by {#rotate}.

    # @param x [Numeric] horizontal component
    # @param y [Numeric] vertical component
    # @return [FoundryMap::Vector]
    def initialize(x = 0.0, y = 0.0)
      @x = x.to_f
      @y = y.to_f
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
      o = self.class.coerce(other)
      self.class.new(x + o.x, y + o.y)
    end

    # @param other [FoundryMap::Vector, Array(Numeric, Numeric), Hash] vector-like value to subtract
    # @return [FoundryMap::Vector]
    def -(other)
      o = self.class.coerce(other)
      self.class.new(x - o.x, y - o.y)
    end

    # @param other [Numeric, FoundryMap::Vector, Array(Numeric, Numeric), Hash] scalar or vector-like value
    # @return [FoundryMap::Vector]
    def *(other)
      return self.class.new(x * other, y * other) if other.is_a?(Numeric) # scalar multiply

      elementwise_mul(other)
    end

    # Useful helpers
    # @return [Array(Float, Float)]
    def to_a = [x, y]

    # @return [Hash{Symbol => Float}]
    def to_h = { x: x, y: y }

    # @param other [Object] value to compare
    # @return [Boolean]
    def ==(other)
      o = self.class.coerce(other)
      x == o.x && y == o.y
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

    private

    def elementwise_mul(other)
      o = self.class.coerce(other)
      self.class.new(x * o.x, y * o.y)
    end
    # rubocop:enable Naming/MethodParameterName
  end
end
