# frozen_string_literal: true

require "rspec"
require_relative "../../lib/foundry_map/wall_segment"
require_relative "../../lib/foundry_map/geometry"

RSpec.describe FoundryMap::Geometry do
  # Use a real WallSegment since it includes the module
  let(:seg) { FoundryMap::WallSegment.new(c: [1, 0, 0, 1]) } # (1,0) and (0,1)

  describe "#rotate_and_offset (private)" do
    it "raises when given an odd number of coordinates" do
      expect do
        seg.send(:rotate_and_offset, [1, 2, 3]) # odd length
      end.to raise_error(ArgumentError, /even number/)
    end

    it "applies SCALE before rotation and offset" do
      # Start (1,0). Scale by 2 => (2,0). Rotate 90° => (0,2). No offset => (0,2)
      out = seg.send(:rotate_and_offset, [1, 0], scale: 2.0, degrees: 90)
      expect(out).to eq([0, 2])
    end

    it "scales without rotation when degrees = 0" do
      out = seg.send(:rotate_and_offset, [2, 2], scale: 0.5, degrees: 0)
      expect(out).to eq([1, 1])
    end

    it "applies an offset after rotation" do
      # (1,0) rotated 90° => (0,1), then + (5,-2) => (5,-1)
      out = seg.send(:rotate_and_offset, [1, 0], degrees: 90, offset_x: 5, offset_y: -2)
      expect(out).to eq([5, -1])
    end

    it "rounds results to exact pixels" do
      # 45° rotation of (1,1): (~0, ~1.414) => [0, 1]
      out = seg.send(:rotate_and_offset, [1.0, 1.0], degrees: 45)
      expect(out).to eq([0, 1])
    end
  end

  describe "#transform / #transform!" do
    it "returns a new transformed segment without mutating the original" do
      original = FoundryMap::WallSegment.new(c: [10, 0, 0, 10])

      rotated = original.transform(scale: 1.0, degrees: 90, offset_x: 5, offset_y: -3)

      expect(rotated).not_to equal(original)
      expect(rotated.c).to eq([5, 7, -5, -3]) # (10,0)->(0,10)->(+5,-3); (0,10)->(-10,0)->(+5,-3)
      expect(original.c).to eq([10, 0, 0, 10]) # unchanged
    end

    it "mutates the segment in-place with transform!" do
      s = FoundryMap::WallSegment.new(c: [10, 0, 0, 10])

      s.transform!(scale: 1.0, degrees: 90, offset_x: 5, offset_y: -3)

      expect(s.c).to eq([5, 7, -5, -3])
    end

    it "applies scale before rotation and offset" do
      s = FoundryMap::WallSegment.new(c: [1, 0, 0, 1])

      # scale 2 => [(2,0),(0,2)], rotate 90° => [(0,2),(-2,0)], offset (1,-1) => [(1,1),(-1,-1)]
      t = s.transform(scale: 2.0, degrees: 90, offset_x: 1, offset_y: -1)

      expect(t.c).to eq([1, 1, -1, -1])
    end

    it "preserves non-coordinate attributes on transform" do
      s = FoundryMap::WallSegment.new(c: [2, 2], move: 99, sight: 7, flags: { "k" => "v" })

      t = s.transform(scale: 0.5, degrees: 0, offset_x: 0, offset_y: 0)

      expect(t.move).to  eq(99)
      expect(t.sight).to eq(7)
      expect(t.flags).to eq({ "k" => "v" })
      expect(t.c).to     eq([1, 1]) # (2,2) * 0.5
    end
  end
end
