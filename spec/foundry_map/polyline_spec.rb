# frozen_string_literal: true

RSpec.describe FoundryMap::Polyline do
  subject(:polyline) { described_class.new([[0, 0], [3, 0], [3, 4]]) }

  describe 'construction and measurements' do
    it 'coerces finite points and exposes ordered measurements' do
      points = [[0, 0], { x: 3, y: 0 }, FoundryMap::Vector.new(3, 4)]
      result = described_class.new(points)
      expected = points.map { |point| FoundryMap::Vector.coerce(point) }
      expect([result.points, result.segments, result.length, result.cumulative_lengths])
        .to eq([expected, expected.each_cons(2).to_a, 7.0, [0.0, 3.0, 7.0]])
    end

    it 'returns defensive geometry and measurement collections' do
      result = described_class.new([[0, 0], [3, 0], [3, 4]])
      result.points.clear
      result.segments.first.clear
      result.cumulative_lengths << 9
      expect([result.points.length, result.segments.first.length, result.cumulative_lengths]).to eq([3, 2, [0, 3, 7]])
    end

    it 'retains non-consecutive duplicates for closed paths' do
      result = described_class.new([[0, 0], [1, 0], [0, 0]])
      expect([result.points.first, result.length]).to eq([result.points.last, 2.0])
    end

    it 'rejects fewer than two points' do
      [nil, [], [[0, 0]]].each do |points|
        expect { described_class.new(points) }.to raise_error(ArgumentError, /at least two/)
      end
    end

    it 'rejects consecutive duplicates' do
      expect { described_class.new([[0, 0], [0, 0]]) }.to raise_error(ArgumentError, /distinct/)
    end

    it 'rejects non-finite components' do
      expect { described_class.new([[0, 0], [Float::INFINITY, 1]]) }.to raise_error(ArgumentError, /finite/)
    end
  end

  describe 'distance sampling' do
    it 'returns exact endpoints and interpolated interior points' do
      samples = [polyline.point_at_distance(0), polyline.point_at_distance(polyline.length),
                 polyline.point_at_distance(1.5), polyline.point_at_distance(5), polyline.point_at_distance(3)]
      expect(samples).to match([polyline.points.first, polyline.points.last,
                                FoundryMap::Vector.new(1.5, 0), FoundryMap::Vector.new(3, 2),
                                FoundryMap::Vector.new(3, 0)])
    end

    it 'uses outgoing tangent at an interior vertex and final segment at the endpoint' do
      vectors = [polyline.tangent_at_distance(0), polyline.tangent_at_distance(3),
                 polyline.tangent_at_distance(7), polyline.normal_at_distance(1),
                 polyline.normal_at_distance(4)]
      expect(vectors).to match([FoundryMap::Vector.new(1, 0), FoundryMap::Vector.new(0, 1),
                                FoundryMap::Vector.new(0, 1), FoundryMap::Vector.new(0, 1),
                                FoundryMap::Vector.new(-1, 0)])
    end

    it 'rejects non-finite and out-of-range point distances' do
      [-0.1, 7.1, Float::INFINITY, Float::NAN, Complex(1, 0), '1'].each do |distance|
        expect { polyline.point_at_distance(distance) }.to raise_error(ArgumentError, /distance/)
      end
    end

    it 'rejects non-finite and out-of-range tangent distances' do
      [-0.1, 7.1, Float::INFINITY, Float::NAN, Complex(1, 0), '1'].each do |distance|
        expect { polyline.tangent_at_distance(distance) }.to raise_error(ArgumentError, /distance/)
      end
    end
  end

  describe '.segments_intersect?' do
    it 'detects crossing and endpoint touching' do
      results = [described_class.segments_intersect?([0, 0], [2, 2], [0, 2], [2, 0]),
                 described_class.segments_intersect?([0, 0], [1, 0], [1, 0], [2, 1])]
      expect(results).to eq([true, true])
    end

    it 'detects collinear overlap in every endpoint orientation' do
      segments = [[[0, 0], [3, 0], [1, 0], [2, 0]], [[1, 0], [2, 0], [0, 0], [3, 0]],
                  [[0, 0], [2, 0], [-1, 0], [1, 0]], [[0, 0], [2, 0], [1, 0], [3, 0]]]
      expect(segments.map { |points| described_class.segments_intersect?(*points) }).to all(be(true))
    end

    it 'rejects parallel, collinear-disjoint, and separated segments' do
      segments = [[[0, 0], [2, 0], [0, 1], [2, 1]], [[0, 0], [1, 0], [2, 0], [3, 0]],
                  [[0, 0], [1, 1], [2, 0], [3, 1]]]
      expect(segments.map { |points| described_class.segments_intersect?(*points) }).to all(be(false))
    end

    it 'honors caller-supplied absolute tolerance' do
      default = described_class.segments_intersect?([0, 0], [1, 0], [1 + 1e-10, 0], [2, 0])
      strict = described_class.segments_intersect?([0, 0], [1, 0], [1 + 1e-10, 0], [2, 0], epsilon: 1e-12)
      expect([default, strict]).to eq([true, false])
    end

    it 'rejects invalid tolerances' do
      [-1, Float::NAN, Float::INFINITY, Complex(1, 0), '0'].each do |epsilon|
        expect { described_class.segments_intersect?([0, 0], [1, 0], [0, 1], [1, 1], epsilon:) }
          .to raise_error(ArgumentError, /epsilon/)
      end
    end

    it 'rejects non-finite points' do
      expect { described_class.segments_intersect?([0, 0], [Float::NAN, 0], [0, 1], [1, 1]) }
        .to raise_error(ArgumentError, /finite/)
    end
  end
end
