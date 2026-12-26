# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Independent check on the actual rounded blocking polygon against reserved
    # five-pixel cells. A corner contact also counts as a collision.
    class Obstacles
      # Use the same unfeathered union as the placement evaluator.
      def initialize(corridor)
        @corridor = corridor
      end

      # Check only cells in the blocking ring's bounding box.
      def blocked?(walls)
        return false unless walls.first&.move == 20

        @edges = walls.map(&:c)
        xs, ys = @edges.map { |edge| edge.first(2) }.transpose
        overlaps?(cells(xs), cells(ys))
      end

      private

      def overlaps?(columns, rows)
        rows.any? do |row|
          columns.any? { |col| @corridor.getbyte((row * 800) + col).positive? && hit?(col * 5, row * 5) }
        end
      end

      def cells(values)
        [0, (values.min - 1).div(5)].max..[799, values.max.div(5)].min
      end

      def hit?(left, top)
        return true if @edges.any? { |edge| intersects?(edge, left, top) }

        @edges.count do |x1, y1, x2, y2|
          (y1 > top) != (y2 > top) && left < x1 + ((x2 - x1) * (top - y1).fdiv(y2 - y1))
        end.odd?
      end

      def intersects?(edge, left, top)
        x1, y1, x2, y2 = edge
        low, high = interval(x1, x2, left)
        bottom, upper = interval(y1, y2, top)
        [low, bottom, 0].max <= [high, upper, 1].min
      end

      def interval(start, finish, boundary)
        return start.between?(boundary, boundary + 5) ? [0, 1] : [2, -1] if start == finish

        [boundary, boundary + 5].map { |v| (v - start).fdiv(finish - start) }.minmax
      end
    end
  end
end
