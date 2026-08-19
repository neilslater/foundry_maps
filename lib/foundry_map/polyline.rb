# frozen_string_literal: true

module FoundryMap
  # Immutable ordered points with cumulative-distance sampling and intersection helpers.
  class Polyline # rubocop:disable Metrics/ClassLength
    DEFAULT_INTERSECTION_EPSILON = 1e-9 # Default absolute tolerance for segment intersection.

    # @param points [Array<FoundryMap::Vector, Array, Hash>] ordered vector-like points
    # @raise [ArgumentError] if fewer than two finite points are supplied or consecutive points repeat
    def initialize(points)
      unless points.is_a?(Array) && points.size >= 2
        raise ArgumentError,
              "points must be an Array containing at least two points"
      end

      @points = points.map { |point| coerce_finite_point(point) }.freeze
      validate_distinct_consecutive_points!
      @segments = @points.each_cons(2).map(&:freeze).freeze
      @cumulative_lengths = build_cumulative_lengths.freeze
      @length = @cumulative_lengths.last
      freeze
    end

    # Return a defensive copy of the ordered points.
    # @return [Array<FoundryMap::Vector>]
    def points = @points.dup

    # Return defensive point-pair segments in declaration order.
    # @return [Array<Array<FoundryMap::Vector>>]
    def segments = @segments.map(&:dup)

    # Return the total Euclidean length.
    # @return [Float]
    attr_reader :length

    # Return cumulative length at each point, beginning with zero.
    # @return [Array<Float>]
    def cumulative_lengths = @cumulative_lengths.dup

    # Interpolate a point at cumulative distance along the polyline.
    # @param distance [Numeric] finite distance in +0..length+
    # @return [FoundryMap::Vector]
    # @raise [ArgumentError] when distance is invalid or outside the polyline
    def point_at_distance(distance)
      sampled_distance = validate_distance(distance)
      return @points.first if sampled_distance.zero?
      return @points.last if sampled_distance == length

      segment_index = segment_index_for(sampled_distance)
      interpolate_point(segment_index, sampled_distance)
    end

    # Return the normalized local tangent at cumulative distance.
    #
    # Interior vertices use their outgoing segment; the final point uses the
    # final segment.
    # @param distance [Numeric] finite distance in +0..length+
    # @return [FoundryMap::Vector]
    def tangent_at_distance(distance)
      sampled_distance = validate_distance(distance)
      segment_index = sampled_distance == length ? @segments.length - 1 : segment_index_for(sampled_distance)
      (@segments[segment_index][1] - @segments[segment_index][0]).normalized
    end

    # Return the counter-clockwise Cartesian normal at cumulative distance.
    # @param distance [Numeric] finite distance in +0..length+
    # @return [FoundryMap::Vector]
    def normal_at_distance(distance) = tangent_at_distance(distance).perpendicular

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

        raise ArgumentError, "point components must be finite"
      rescue NoMethodError, TypeError
        raise ArgumentError, "point components must be finite"
      end

      def validate_epsilon(epsilon)
        unless epsilon.is_a?(Numeric) && !epsilon.is_a?(Complex)
          raise ArgumentError, "epsilon must be a finite non-negative number"
        end

        value = epsilon.to_f
        return value if value.finite? && value >= 0

        raise ArgumentError, "epsilon must be a finite non-negative number"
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

    private

    def interpolate_point(segment_index, sampled_distance)
      segment_start = @points[segment_index]
      fraction = (sampled_distance - @cumulative_lengths[segment_index]) /
                 (@cumulative_lengths[segment_index + 1] - @cumulative_lengths[segment_index])
      segment_start + ((@points[segment_index + 1] - segment_start) * fraction)
    end

    def coerce_finite_point(point) = self.class.__send__(:finite_point, point)

    def validate_distinct_consecutive_points!
      return unless @points.each_cons(2).any? { |left, right| left == right }

      raise ArgumentError, "consecutive polyline points must be distinct"
    end

    def build_cumulative_lengths
      @points.each_cons(2).with_object([0.0]) do |(left, right), lengths|
        lengths << (lengths.last + left.distance_to(right))
      end
    end

    def validate_distance(distance)
      unless distance.is_a?(Numeric) && !distance.is_a?(Complex)
        raise ArgumentError, "distance must be a finite number within 0..#{length}"
      end

      value = distance.to_f
      return value if value.finite? && value >= 0 && value <= length

      raise ArgumentError, "distance must be a finite number within 0..#{length}"
    end

    def segment_index_for(distance)
      @cumulative_lengths.each_index.find { |index| index.positive? && @cumulative_lengths[index] > distance } - 1
    end
  end
end
