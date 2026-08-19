# frozen_string_literal: true

module FoundryMap
  # Generic placement-layer mechanics.
  module Placement
    # Ordered, symmetric rules describing which named raster layers may not overlap.
    class ConflictRules
      # @param layers [Array<String>] ordered unique non-empty layer names
      # @param disallow_overlap [Array<Array(String, String)>] ordered unordered conflict pairs
      # @raise [ArgumentError] if declarations are malformed, duplicate, or unknown
      def initialize(layers:, disallow_overlap:)
        @layers = validate_layers(layers).map { |layer| layer.dup.freeze }.freeze
        @disallow_overlap = validate_pairs(disallow_overlap).map do |pair|
          pair.map { |layer| layer.dup.freeze }.freeze
        end.freeze
        freeze
      end

      # Return layer declarations in stable order.
      # @return [Array<String>]
      def layers = @layers.dup

      # Return conflict pairs in stable declaration order and orientation.
      # @return [Array<Array<String>>]
      def disallow_overlap = @disallow_overlap.map(&:dup)

      # Test whether two declared layers conflict, regardless of pair orientation.
      # @param left [String] first declared layer
      # @param right [String] second declared layer
      # @return [Boolean]
      def conflict?(left, right)
        validate_query_layer!(left)
        validate_query_layer!(right)
        @disallow_overlap.any? { |pair| (pair[0] == left && pair[1] == right) || (pair[0] == right && pair[1] == left) }
      end

      private

      def validate_layers(layers)
        unless layers.is_a?(Array) && layers.all? { |layer| layer.is_a?(String) && !layer.empty? }
          raise ArgumentError, "layers must be an Array of non-empty Strings"
        end
        raise ArgumentError, "layers must not contain duplicates" unless layers.uniq.length == layers.length

        layers
      end

      def validate_pairs(pairs)
        validate_pair_shapes!(pairs)
        validate_pair_layers!(pairs)
        validate_pair_uniqueness!(pairs)
        pairs
      end

      def validate_pair_shapes!(pairs)
        return if pairs.is_a?(Array) && pairs.all? { |pair| valid_pair_shape?(pair) }

        raise ArgumentError, "disallow_overlap must contain two-layer String pairs"
      end

      def validate_pair_layers!(pairs)
        pairs.each do |pair|
          unknown = pair - @layers
          raise ArgumentError, "conflict pair contains undeclared layers: #{unknown.inspect}" unless unknown.empty?
        end
      end

      def validate_pair_uniqueness!(pairs)
        canonical_pairs = pairs.map(&:sort)
        return if canonical_pairs.uniq.length == canonical_pairs.length

        raise ArgumentError, "disallow_overlap must not contain duplicate unordered pairs"
      end

      def valid_pair_shape?(pair)
        pair.is_a?(Array) && pair.length == 2 && pair.all? { |layer| layer.is_a?(String) }
      end

      def validate_query_layer!(layer)
        return if @layers.include?(layer)

        raise ArgumentError, "undeclared layer: #{layer.inspect}"
      end
    end
  end
end
