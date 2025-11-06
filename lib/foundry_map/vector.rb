# frozen_string_literal: true

module FoundryMap
  # Minimal 2D vector with light coercion and a few conveniences.
  class Vector
    # It's normal for 2D vectors to have components x, y
    # rubocop:disable Naming/MethodParameterName
    attr_reader :x, :y

    DEGREES_TO_RADIANS = Math::PI / 180.0

    def initialize(x = 0.0, y = 0.0)
      @x = x.to_f
      @y = y.to_f
      freeze
    end

    # Convenience constructors / coercions
    def self.zero = new(0, 0)

    # Accepts Vector, [x, y], { x:, y: }, or two numerics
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

    def coerce(other)
      return [self.class.new(other, other), self] if other.is_a?(Numeric)

      [other, self]
    end

    # Basic ops (return new vectors)
    def +(other)
      o = self.class.coerce(other)
      self.class.new(x + o.x, y + o.y)
    end

    def -(other)
      o = self.class.coerce(other)
      self.class.new(x - o.x, y - o.y)
    end

    def *(other)
      return self.class.new(x * other, y * other) if other.is_a?(Numeric) # scalar multiply

      elementwise_mul(other)
    end

    # Useful helpers
    def to_a = [x, y]
    def to_h = { x: x, y: y }

    def ==(other)
      o = self.class.coerce(other)
      x == o.x && y == o.y
    rescue StandardError
      false
    end

    alias eql? ==

    def hash
      [x, y].hash
    end

    def round
      self.class.new(x.round, y.round)
    end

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
