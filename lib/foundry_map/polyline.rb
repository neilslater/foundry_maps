# frozen_string_literal: true

module FoundryMap
  # Immutable ordered points with cumulative-distance sampling and intersection helpers.
  class Polyline
    DEFAULT_INTERSECTION_EPSILON = 1e-9 # Default absolute tolerance for segment intersection.

    # @param points [Array<FoundryMap::Vector, Array, Hash>] ordered vector-like points
    # @raise [ArgumentError] if fewer than two finite points are supplied or consecutive points repeat
    def initialize(points)
      unless points.is_a?(Array) && points.size >= 2
        raise ArgumentError,
              'points must be an Array containing at least two points'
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

      raise ArgumentError, 'consecutive polyline points must be distinct'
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

require_relative 'polyline/intersection'
