# frozen_string_literal: true

RSpec.describe FoundryMap::Polyline do
  subject(:polyline) { described_class.new([[0, 0], [3, 0], [3, 4]]) }

  def expect_vector(actual, x_value, y_value, epsilon: 1e-9)
    expect(actual.x).to be_within(epsilon).of(x_value)
    expect(actual.y).to be_within(epsilon).of(y_value)
  end

  describe "construction and measurements" do
    it "coerces finite points and exposes defensive ordered geometry" do
      points = [[0, 0], { x: 3, y: 0 }, FoundryMap::Vector.new(3, 4)]
      result = described_class.new(points)
      expect(result.points).to eq(points.map { |point| FoundryMap::Vector.coerce(point) })
      expect(result.segments).to eq([
                                      [FoundryMap::Vector.new(0, 0), FoundryMap::Vector.new(3, 0)],
                                      [FoundryMap::Vector.new(3, 0), FoundryMap::Vector.new(3, 4)]
                                    ])
      expect(result.length).to eq(7.0)
      expect(result.cumulative_lengths).to eq([0.0, 3.0, 7.0])

      result.points.clear
      result.segments.first.clear
      result.cumulative_lengths << 9
      expect(result.points.length).to eq(3)
      expect(result.segments.first.length).to eq(2)
      expect(result.cumulative_lengths).to eq([0.0, 3.0, 7.0])
    end

    it "retains non-consecutive duplicates for closed paths" do
      result = described_class.new([[0, 0], [1, 0], [0, 0]])
      expect(result.points.first).to eq(result.points.last)
      expect(result.length).to eq(2.0)
    end

    it "rejects fewer than two points, consecutive duplicates, and non-finite components" do
      [nil, [], [[0, 0]]].each do |points|
        expect { described_class.new(points) }.to raise_error(ArgumentError, /at least two/)
      end
      expect { described_class.new([[0, 0], [0, 0]]) }.to raise_error(ArgumentError, /distinct/)
      expect { described_class.new([[0, 0], [Float::INFINITY, 1]]) }.to raise_error(ArgumentError, /finite/)
    end
  end

  describe "distance sampling" do
    it "returns exact endpoints and interpolated interior points" do
      expect(polyline.point_at_distance(0)).to equal(polyline.points.first)
      expect(polyline.point_at_distance(polyline.length)).to equal(polyline.points.last)
      expect_vector(polyline.point_at_distance(1.5), 1.5, 0)
      expect_vector(polyline.point_at_distance(5), 3, 2)
      expect(polyline.point_at_distance(3)).to eq(FoundryMap::Vector.new(3, 0))
    end

    it "uses outgoing tangent at an interior vertex and final segment at the endpoint" do
      expect_vector(polyline.tangent_at_distance(0), 1, 0)
      expect_vector(polyline.tangent_at_distance(3), 0, 1)
      expect_vector(polyline.tangent_at_distance(7), 0, 1)
      expect_vector(polyline.normal_at_distance(1), 0, 1)
      expect_vector(polyline.normal_at_distance(4), -1, 0)
    end

    it "rejects non-finite and out-of-range distances" do
      [-0.1, 7.1, Float::INFINITY, Float::NAN, Complex(1, 0), "1"].each do |distance|
        expect { polyline.point_at_distance(distance) }.to raise_error(ArgumentError, /distance/)
        expect { polyline.tangent_at_distance(distance) }.to raise_error(ArgumentError, /distance/)
      end
    end
  end

  describe ".segments_intersect?" do
    it "detects crossing and endpoint touching" do
      expect(described_class.segments_intersect?([0, 0], [2, 2], [0, 2], [2, 0])).to be(true)
      expect(described_class.segments_intersect?([0, 0], [1, 0], [1, 0], [2, 1])).to be(true)
    end

    it "detects collinear overlap in every endpoint orientation" do
      expect(described_class.segments_intersect?([0, 0], [3, 0], [1, 0], [2, 0])).to be(true)
      expect(described_class.segments_intersect?([1, 0], [2, 0], [0, 0], [3, 0])).to be(true)
      expect(described_class.segments_intersect?([0, 0], [2, 0], [-1, 0], [1, 0])).to be(true)
      expect(described_class.segments_intersect?([0, 0], [2, 0], [1, 0], [3, 0])).to be(true)
    end

    it "rejects parallel, collinear-disjoint, and separated segments" do
      expect(described_class.segments_intersect?([0, 0], [2, 0], [0, 1], [2, 1])).to be(false)
      expect(described_class.segments_intersect?([0, 0], [1, 0], [2, 0], [3, 0])).to be(false)
      expect(described_class.segments_intersect?([0, 0], [1, 1], [2, 0], [3, 1])).to be(false)
    end

    it "honors caller-supplied absolute tolerance" do
      expect(described_class.segments_intersect?([0, 0], [1, 0], [1 + 1e-10, 0], [2, 0])).to be(true)
      expect(described_class.segments_intersect?([0, 0], [1, 0], [1 + 1e-10, 0], [2, 0], epsilon: 1e-12))
        .to be(false)
    end

    it "rejects invalid tolerance and non-finite points" do
      [-1, Float::NAN, Float::INFINITY, Complex(1, 0), "0"].each do |epsilon|
        expect { described_class.segments_intersect?([0, 0], [1, 0], [0, 1], [1, 1], epsilon:) }
          .to raise_error(ArgumentError, /epsilon/)
      end
      expect { described_class.segments_intersect?([0, 0], [Float::NAN, 0], [0, 1], [1, 1]) }
        .to raise_error(ArgumentError, /finite/)
    end
  end
end
