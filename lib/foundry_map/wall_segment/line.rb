# frozen_string_literal: true

module FoundryMap
  class WallSegment
    # Utility for handling Foundry "c" coordinate forms and coercion.
    # Responsible for producing two vectors (c_start, c_end) from supported inputs.
    class Line
      # @return [FoundryMap::Vector] start coordinate
      attr_reader :c_start

      # @return [FoundryMap::Vector] end coordinate
      attr_reader :c_end

      # Build from any of:
      # - c: [x1,y1,x2,y2]
      # - c_start: (Vector | [x,y] | hash with x/y keys) AND c_end: same
      # If neither provided, raises ArgumentError.
      #
      # @param coordinates [Hash] +c+, +c_start+, and +c_end+ keyword coordinates
      # @return [FoundryMap::WallSegment::Line]
      def initialize(**coordinates)
        validate_coordinate_keys!(coordinates)
        assign_coordinates(coordinates)
      end

      # Build from a stringified/symbolized source hash (as prepared by WallSegment)
      #
      # @param src_hash [Hash] source hash containing c or c_start/c_end
      # @return [FoundryMap::WallSegment::Line]
      def self.from_source(src_hash)
        new(
          c: src_hash['c'],
          c_start: src_hash['c_start'],
          c_end: src_hash['c_end']
        )
      end

      # Foundry-style array of four **integers**: [x1, y1, x2, y2]
      #
      # @return [Array(Integer, Integer, Integer, Integer)]
      def c
        [@c_start.x.round, @c_start.y.round, @c_end.x.round, @c_end.y.round]
      end

      # Deep copy (Vectors are immutable; still construct a new Line)
      #
      # @return [FoundryMap::WallSegment::Line]
      def clone
        self.class.new(c_start: @c_start.to_h, c_end: @c_end.to_h)
      end

      private

      def validate_coordinate_keys!(coordinates)
        unexpected = coordinates.keys - %i[c c_start c_end]
        raise ArgumentError, "unknown keyword: #{unexpected.first.inspect}" unless unexpected.empty?
      end

      def assign_coordinates(coordinates)
        foundry_coordinates = coordinates[:c]
        if foundry_coordinates
          @c_start, @c_end = parse_c_array(foundry_coordinates)
        else
          assign_endpoint_coordinates(coordinates[:c_start], coordinates[:c_end])
        end
      end

      def assign_endpoint_coordinates(start_coordinate, end_coordinate)
        unless start_coordinate && end_coordinate
          raise ArgumentError, 'You must supply either c: [x1,y1,x2,y2] or both c_start: and c_end:.'
        end

        @c_start = coerce_vector_like(start_coordinate)
        @c_end = coerce_vector_like(end_coordinate)
      end

      def parse_c_array(arr)
        unless arr.is_a?(Array) && arr.size == 4
          raise ArgumentError, 'c must be an Array of 4 numbers: [x1, y1, x2, y2]'
        end

        s = FoundryMap::Vector.new(arr[0], arr[1])
        e = FoundryMap::Vector.new(arr[2], arr[3])
        [s, e]
      end

      # Accepts Vector, [x,y], {x:,y:}, or {"x","y"}
      def coerce_vector_like(value)
        case value
        when FoundryMap::Vector then value
        when Array then FoundryMap::Vector.new(value[0] || 0, value[1] || 0)
        when Hash then coerce_hash_to_vector(value)
        else
          FoundryMap::Vector.coerce(value)
        end
      end

      def coerce_hash_to_vector(hash)
        x = hash.key?('x') ? hash['x'] : hash[:x]
        y = hash.key?('y') ? hash['y'] : hash[:y]
        FoundryMap::Vector.new(x || 0, y || 0)
      end
    end
  end
end
