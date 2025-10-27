# frozen_string_literal: true

RSpec.describe FoundryMap::Geometry do
  # Use a real WallSegment since it includes the module
  let(:seg) { FoundryMap::WallSegment.new(c: [1, 0, 0, 1]) } # two points: (1,0) and (0,1)

  describe "#rotate_and_offset (private)" do
    it "raises when given an odd number of coordinates" do
      expect {
        seg.send(:rotate_and_offset, [1, 2, 3]) # odd length
      }.to raise_error(ArgumentError, /even number/)
    end

    it "rotates 90 degrees counter-clockwise about the origin" do
      # (1,0)->(0,1), (0,1)->(-1,0)
      out = seg.send(:rotate_and_offset, [1, 0, 0, 1], degrees: 90)
      expect(out).to eq([0, 1, -1, 0])
    end

    it "applies an offset after rotation" do
      # Rotate (1,0) by 90 => (0,1), then add (+5, -2) => (5, -1)
      out = seg.send(:rotate_and_offset, [1, 0], degrees: 90, offset_x: 5, offset_y: -2)
      expect(out).to eq([5, -1])
    end

    it "rounds results to exact pixels" do
      # 45 degrees rotation of (1,1): x' ~ 0, y' ~ 1.414.. -> [0, 1]
      out = seg.send(:rotate_and_offset, [1.0, 1.0], degrees: 45)
      expect(out).to eq([0, 1])
    end
  end

  describe "#transform / #transform!" do
    it "returns a new transformed segment without mutating the original" do
      original = FoundryMap::WallSegment.new(c: [10, 0, 0, 10])

      rotated = original.transform(degrees: 90, offset_x: 5, offset_y: -3)

      # Check new instance
      expect(rotated).not_to equal(original)
      expect(rotated.c).to eq([5, 7, -5, -3]) # (10,0)->(0,10)->(+5,-3); (0,10)->(-10,0)->(+5,-3)

      # Original unchanged
      expect(original.c).to eq([10, 0, 0, 10])
    end

    it "mutates the segment in-place with transform!" do
      s = FoundryMap::WallSegment.new(c: [10, 0, 0, 10])

      s.transform!(degrees: 90, offset_x: 5, offset_y: -3)

      expect(s.c).to eq([5, 7, -5, -3])
    end

    it "preserves non-coordinate attributes on transform" do
      s = FoundryMap::WallSegment.new(c: [1, 0], move: 99, sight: 7, flags: { "k" => "v" })

      t = s.transform(degrees: 0, offset_x: 1, offset_y: 2)

      expect(t.move).to  eq(99)
      expect(t.sight).to eq(7)
      expect(t.flags).to eq({ "k" => "v" })
      expect(t.c).to eq([2, 2])
    end
  end
end
