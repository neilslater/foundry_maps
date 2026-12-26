# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # A reproducible failure of all twenty whole-layout attempts.
    class Exhausted < Error
      # Measurements for every rejected candidate.
      attr_reader :attempts

      # Retain the reasons for every retry.
      def initialize(attempts)
        @attempts = attempts
        super("No valid layout in 20 attempts (#{attempts.map { |a| a[:error] }.tally})")
      end
    end

    # Seeded complete path layout with separate placement and painting fields.
    class Layout
      # Result fields in map coordinates and the diagnostic record.
      attr_reader :corridor, :clearing, :depth, :detail, :masks, :attempts

      # Attempt fresh geometry from advancing streams until every check passes.
      def initialize(config)
        @branches = config.data['branches']
        @streams = @branches.map { |b| config.random("path/branch/#{b['id']}") }
        @meeting = config.random('path/meeting')
        @turn = config.random('path/clearing')
        @attempts = []
        20.times { return if attempt? }
        raise Exhausted, attempts
      end

      private

      def samples
        input = [@meeting.rand, @meeting.rand, @turn.rand]
        @turn.rand # second clearing phase reserved for reproducibility
        @branches.zip(@streams).each do |branch, stream|
          input.concat(branch.values_at('bearing_degrees', 'width_squares', 'windiness'))
          copy = stream.dup
          input.concat(Array.new(16) { copy.rand })
        end
        input
      end

      def attempt?
        error, meeting, metrics, steps, @corridor, @clearing, @depth, @detail, @masks = Native.layout(samples)
        arms = metrics.zip(@streams).map do |row, stream|
          row.first.times { stream.rand }
          %i[draws length peak mean slide lateral clearance cubics].zip(row).to_h
        end
        attempts << { meeting:, arms:, steps:, error: }
        error.nil?
      end
    end
  end
end
