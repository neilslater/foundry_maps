# frozen_string_literal: true

module FoundryMap
  module Placement
    # One oriented candidate-versus-accumulated conflict discovered during evaluation.
    class Conflict
      # @return [String] candidate contribution layer
      attr_reader :candidate_layer

      # @return [String] accumulated canvas layer
      attr_reader :accumulated_layer

      # @param candidate_layer [String] candidate contribution layer
      # @param accumulated_layer [String] accumulated canvas layer
      # @param pair [Array<String>] rule pair in its declared orientation
      def initialize(candidate_layer:, accumulated_layer:, pair:)
        @candidate_layer = candidate_layer.dup.freeze
        @accumulated_layer = accumulated_layer.dup.freeze
        @pair = pair.map { |layer| layer.dup.freeze }.freeze
        freeze
      end

      # Return the conflict pair exactly as declared by the rule.
      # @return [Array<String>]
      def pair = @pair.dup

      # Compare conflicts by their public values.
      # @param other [Object] comparison value
      # @return [Boolean]
      def ==(other)
        other.is_a?(self.class) && candidate_layer == other.candidate_layer &&
          accumulated_layer == other.accumulated_layer && pair == other.pair
      end

      alias eql? ==

      # Hash conflicts by their public values.
      # @return [Integer]
      def hash = [candidate_layer, accumulated_layer, pair].hash
    end

    # Immutable placement evaluation outcome.
    class Result
      # @param conflicts [Array<FoundryMap::Placement::Conflict>] discovered conflicts
      def initialize(conflicts:)
        @conflicts = conflicts.dup.freeze
        freeze
      end

      # Report whether no conflicts were found.
      # @return [Boolean]
      def accepted? = @conflicts.empty?

      # Return discovered conflicts in stable rule/orientation order.
      # @return [Array<FoundryMap::Placement::Conflict>]
      def conflicts = @conflicts.dup
    end

    # Validates, checks, and maximum-composes generic named placement masks.
    class Evaluator
      # @param rules [FoundryMap::Placement::ConflictRules] conflict declarations
      # @param threshold [Numeric] inclusive normalized occupancy threshold
      def initialize(rules:, threshold: RasterMask::DEFAULT_THRESHOLD)
        raise ArgumentError, "rules must be a FoundryMap::Placement::ConflictRules" unless rules.is_a?(ConflictRules)

        @rules = rules
        @threshold = validate_threshold!(threshold)
        freeze
      end

      # Validate and read-only evaluate a candidate against accumulated masks.
      # @param accumulated [Hash{String => FoundryMap::RasterMask}] full-map layer canvases
      # @param candidate [Hash{String => FoundryMap::RasterMask}] asset-local contributions
      # @param offset [Array(Integer, Integer)] shared candidate top-left coordinate
      # @return [FoundryMap::Placement::Result]
      def evaluate(accumulated:, candidate:, offset:)
        validate_inputs!(accumulated, candidate, offset)
        Result.new(conflicts: find_conflicts(accumulated, candidate, offset))
      end

      # Check a candidate and maximum-compose every contribution only when accepted.
      # @param accumulated [Hash{String => FoundryMap::RasterMask}] mutable full-map layer canvases
      # @param candidate [Hash{String => FoundryMap::RasterMask}] asset-local contributions
      # @param offset [Array(Integer, Integer)] shared candidate top-left coordinate
      # @return [FoundryMap::Placement::Result]
      def place!(accumulated:, candidate:, offset:)
        result = evaluate(accumulated:, candidate:, offset:)
        return result unless result.accepted?

        candidate.each do |layer, contribution|
          accumulated.fetch(layer).maximum!(contribution, offset:)
        end
        result
      end

      private

      def validate_threshold!(threshold)
        unless threshold.is_a?(Numeric) && !threshold.is_a?(Complex)
          raise ArgumentError, "threshold must be a finite number in 0.0..1.0"
        end

        value = threshold.to_f
        return value if value.finite? && value.between?(0.0, 1.0)

        raise ArgumentError, "threshold must be a finite number in 0.0..1.0"
      end

      def validate_inputs!(accumulated, candidate, offset)
        validate_accumulated!(accumulated)
        validate_candidate!(candidate)
        return if offset.is_a?(Array) && offset.length == 2 && offset.all?(Integer)

        raise ArgumentError, "offset must be [Integer, Integer]"
      end

      def validate_accumulated!(accumulated)
        raise ArgumentError, "accumulated must be a Hash" unless accumulated.is_a?(Hash)

        validate_accumulated_layers!(accumulated)
        validate_accumulated_values!(accumulated)
        validate_accumulated_dimensions!(accumulated)
      end

      def validate_accumulated_layers!(accumulated)
        expected_layers = @rules.layers
        return if accumulated.length == expected_layers.length && (accumulated.keys - expected_layers).empty?

        raise ArgumentError, "accumulated layers must exactly match #{expected_layers.inspect}"
      end

      def validate_accumulated_values!(accumulated)
        return if accumulated.values.all?(RasterMask)

        raise ArgumentError, "accumulated values must be FoundryMap::RasterMask instances"
      end

      def validate_accumulated_dimensions!(accumulated)
        dimensions = accumulated.values.map { |mask| [mask.width, mask.height] }.uniq
        return if dimensions.length == 1

        raise ArgumentError, "accumulated canvases must have identical dimensions"
      end

      def validate_candidate!(candidate)
        raise ArgumentError, "candidate must be a Hash" unless candidate.is_a?(Hash)

        unknown = candidate.keys - @rules.layers
        raise ArgumentError, "candidate contains undeclared layers: #{unknown.inspect}" unless unknown.empty?
        return if candidate.values.all?(RasterMask)

        raise ArgumentError, "candidate values must be FoundryMap::RasterMask instances"
      end

      def find_conflicts(accumulated, candidate, offset)
        context = { accumulated:, candidate:, offset: }
        @rules.disallow_overlap.each_with_object([]) do |pair, conflicts|
          left, right = pair
          add_conflict(conflicts, context, left, right, pair)
          add_conflict(conflicts, context, right, left, pair) unless left == right
        end
      end

      def add_conflict(conflicts, context, candidate_layer, accumulated_layer, pair)
        contribution = context[:candidate][candidate_layer]
        return unless contribution
        return unless conflict_overlap?(context, contribution, accumulated_layer)

        conflicts << Conflict.new(candidate_layer:, accumulated_layer:, pair:)
      end

      def conflict_overlap?(context, contribution, accumulated_layer)
        context[:accumulated].fetch(accumulated_layer)
                             .overlaps?(contribution, offset: context[:offset], threshold: @threshold)
      end
    end
  end
end
