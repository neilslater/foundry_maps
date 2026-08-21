# frozen_string_literal: true

module FoundryMap
  # Numeric validation helpers for Vector.
  class Vector
    private

    def finite_scalar(value, name)
      raise ArgumentError, "#{name} must be a finite number" unless value.is_a?(Numeric) && !value.is_a?(Complex)

      scalar = value.to_f
      raise ArgumentError, "#{name} must be a finite number" unless scalar.finite?

      scalar
    end

    def finite_vector!
      return self if x.finite? && y.finite?

      raise ArgumentError, 'vector components must be finite'
    end

    def finite_coerced_vector(value)
      self.class.coerce(value).tap { |vector| vector.__send__(:finite_vector!) }
    rescue NoMethodError, TypeError
      raise ArgumentError, 'vector components must be finite'
    end

    def elementwise_mul(other)
      other_vector = self.class.coerce(other)
      self.class.new(x * other_vector.x, y * other_vector.y)
    end
  end
end
