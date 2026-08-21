# frozen_string_literal: true

module FoundryMap
  # Segment-intersection operations for Polyline.
  class Polyline
    # Test two finite line segments for crossing, endpoint touching, or collinear overlap.
    # @param a_start [FoundryMap::Vector, Array, Hash] first segment start
    # @param a_end [FoundryMap::Vector, Array, Hash] first segment end
    # @param b_start [FoundryMap::Vector, Array, Hash] second segment start
    # @param b_end [FoundryMap::Vector, Array, Hash] second segment end
    # @param epsilon [Numeric] non-negative absolute tolerance
    # @return [Boolean]
    def self.segments_intersect?(a_start, a_end, b_start, b_end, epsilon: DEFAULT_INTERSECTION_EPSILON)
      tolerance = validate_epsilon(epsilon)
      points = [a_start, a_end, b_start, b_end].map { |point| finite_point(point) }
      signs = intersection_signs(points, tolerance)
      proper_intersection?(signs) || collinear_intersection?(points, signs, tolerance)
    end

    class << self
      private

      def finite_point(point)
        vector = Vector.coerce(point)
        return vector if vector.x.finite? && vector.y.finite?

        raise ArgumentError, 'point components must be finite'
      rescue NoMethodError, TypeError
        raise ArgumentError, 'point components must be finite'
      end

      def validate_epsilon(epsilon)
        unless epsilon.is_a?(Numeric) && !epsilon.is_a?(Complex)
          raise ArgumentError, 'epsilon must be a finite non-negative number'
        end

        value = epsilon.to_f
        return value if value.finite? && value >= 0

        raise ArgumentError, 'epsilon must be a finite non-negative number'
      end

      def orientation(start_point, end_point, point)
        ((end_point.x - start_point.x) * (point.y - start_point.y)) -
          ((end_point.y - start_point.y) * (point.x - start_point.x))
      end

      def orientation_sign(value, epsilon)
        return 0 if value.abs <= epsilon

        value.positive? ? 1 : -1
      end

      def intersection_signs(points, tolerance)
        a_start, a_end, b_start, b_end = points
        [orientation(a_start, a_end, b_start), orientation(a_start, a_end, b_end),
         orientation(b_start, b_end, a_start), orientation(b_start, b_end, a_end)]
          .map { |value| orientation_sign(value, tolerance) }
      end

      def proper_intersection?(signs)
        signs.none?(&:zero?) && signs[0] != signs[1] && signs[2] != signs[3]
      end

      def collinear_intersection?(points, signs, tolerance)
        a_start, a_end, b_start, b_end = points
        checks = [
          [signs[0], a_start, b_start, a_end],
          [signs[1], a_start, b_end, a_end],
          [signs[2], b_start, a_start, b_end],
          [signs[3], b_start, a_end, b_end]
        ]
        checks.any? do |sign, start_point, point, end_point|
          sign.zero? && on_segment?(start_point, point, end_point, tolerance)
        end
      end

      def on_segment?(start_point, point, end_point, epsilon)
        within_axis?(point.x, start_point.x, end_point.x, epsilon) &&
          within_axis?(point.y, start_point.y, end_point.y, epsilon)
      end

      def within_axis?(value, segment_start, segment_end, epsilon)
        minimum, maximum = [segment_start, segment_end].minmax
        value.between?(minimum - epsilon, maximum + epsilon)
      end
    end
  end
end
