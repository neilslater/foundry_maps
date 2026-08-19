# frozen_string_literal: true

require_relative "../../lib/foundry_map/vector"

RSpec.describe FoundryMap::Vector do
  def vector(x_value, y_value)
    described_class.new(x_value, y_value)
  end

  def be_close_vec(expected, eps = 1e-9)
    satisfy("be close to (#{expected.x}, #{expected.y})") do |actual|
      (actual.x - expected.x).abs <= eps && (actual.y - expected.y).abs <= eps
    end
  end

  describe ".zero" do
    it "returns a (0,0) vector" do
      v = described_class.zero
      expect(v.x).to eq(0.0)
      expect(v.y).to eq(0.0)
    end
  end

  describe ".coerce" do
    it "returns the same vector when passed a Vector" do
      v = described_class.new(3, 4)
      expect(described_class.coerce(v)).to equal(v)
    end

    it "coerces from an Array [x, y]" do
      v = described_class.coerce([5, 6])
      expect(v).to be_a(described_class)
      expect(v).to be_close_vec(vector(5.0, 6.0))
    end

    it "coerces from a Hash {x:, y:}" do
      v = described_class.coerce({ x: 7, y: 8 })
      expect(v).to be_close_vec(vector(7.0, 8.0))
    end

    it "coerces from two numerics" do
      v = described_class.coerce(9, 10)
      expect(v).to be_close_vec(vector(9.0, 10.0))
    end

    it "falls back to (0,0) for a single non-collection value" do
      v = described_class.coerce(42)
      expect(v).to be_close_vec(vector(0.0, 0.0))
    end
  end

  describe "#initialize" do
    it "stores components as floats" do
      v = described_class.new(1, 2)
      expect(v.x).to be_a(Float)
      expect(v.y).to be_a(Float)
      expect(v).to be_close_vec(vector(1.0, 2.0))
    end
  end

  describe "#coerce" do
    it "returns an unsupported left operand unchanged" do
      object = Object.new
      expect(vector(1, 2).coerce(object)).to eq([object, vector(1, 2)])
    end
  end

  describe "arithmetic operators" do
    let(:a) { described_class.new(3, 5) }
    let(:b) { described_class.new(2, -1) }

    describe "#+" do
      it "adds component-wise with another vector" do
        expect(a + b).to be_close_vec(vector(5.0, 4.0))
      end

      it "accepts array-like input" do
        expect(a + [1, 2]).to be_close_vec(vector(4.0, 7.0))
      end

      it "accepts hash-like input" do
        expect(a + { x: -3, y: 4 }).to be_close_vec(vector(0.0, 9.0))
      end
    end

    describe "#-" do
      it "subtracts component-wise with another vector" do
        expect(a - b).to be_close_vec(vector(1.0, 6.0))
      end

      it "accepts array-like input" do
        expect(a - [10, 1]).to be_close_vec(vector(-7.0, 4.0))
      end

      it "accepts hash-like input" do
        expect(a - { x: 3, y: 6 }).to be_close_vec(vector(0.0, -1.0))
      end
    end

    describe "#*" do
      it "multiplies component-wise with another vector" do
        expect(a * b).to be_close_vec(vector(6.0, -5.0))
      end

      it "accepts array-like input for component-wise multiply" do
        expect(a * [2, 10]).to be_close_vec(vector(6.0, 50.0))
      end

      it "accepts hash-like input for component-wise multiply" do
        expect(a * { x: -1, y: 0.5 }).to be_close_vec(vector(-3.0, 2.5))
      end

      it "accepts scalar input for scalar multiply" do
        expect(a * 1.5).to be_close_vec(vector(4.5, 7.5))
      end

      it "coerces scalar on left for scalar multiply" do
        expect(2 * b).to be_close_vec(vector(4, -2))
      end
    end
  end

  describe "helpers" do
    let(:v) { described_class.new(1.2, -3.4) }

    it "#to_a returns [x, y]" do
      expect(v.to_a).to eq([1.2, -3.4])
    end

    it "#to_h returns {x:, y:}" do
      expect(v.to_h).to eq({ x: 1.2, y: -3.4 })
    end
  end

  describe "equality & hashing" do
    it "compares by value" do
      v1 = described_class.new(2, 3)
      v2 = described_class.new(2.0, 3.0)
      v3 = described_class.new(2, 3.1)
      expect(v1).to eq(v2)
      expect(v1).not_to eq(v3)
    end

    it "has a stable hash based on components" do
      v1 = described_class.new(2, 3)
      v2 = described_class.new(2.0, 3.0)
      expect(v1.hash).to eq(v2.hash)
      expect([v1].uniq).to include(v2)
    end
  end

  describe "#round" do
    let(:v) { described_class.new(3.2, -4.7) }

    it "returns a new rounded vector" do
      r = v.round
      expect(r).to be_a(described_class)
      expect(r).not_to equal(v)
      expect(r).to be_close_vec(vector(3.0, -5.0))
      # original unchanged
      expect(v).to be_close_vec(vector(3.2, -4.7))
    end
  end

  describe "#rotate" do
    it "returns a rotated copy (counter-clockwise, degrees)" do
      v = described_class.new(1, 0)
      r = v.rotate(90)
      expect(r).to be_close_vec(vector(0.0, 1.0))
      # original unchanged
      expect(v).to be_close_vec(vector(1.0, 0.0))
    end
  end

  describe "measurement operations" do
    let(:v) { vector(3, 4) }

    it "calculates magnitude and scalar division" do
      expect(v.magnitude).to eq(5.0)
      expect(v / 2).to be_close_vec(vector(1.5, 2.0))
    end

    it "calculates dot products with vector-like values" do
      expect(v.dot(vector(-4, 3))).to eq(0.0)
      expect(v.dot([2, 1])).to eq(10.0)
      expect(v.dot({ x: 1, y: -1 })).to eq(-1.0)
    end

    it "normalizes and calculates the Cartesian perpendicular" do
      expect(v.normalized).to be_close_vec(vector(0.6, 0.8))
      expect(v.perpendicular).to eq(vector(-4, 3))
    end

    it "calculates point-to-point distance" do
      expect(v.distance_to([0, 0])).to eq(5.0)
      expect(v.distance_to({ x: 6, y: 8 })).to eq(5.0)
    end

    it "rejects zero and invalid scalar division" do
      expect { v / 0 }.to raise_error(ArgumentError, /zero/)
      [Float::INFINITY, Float::NAN, Complex(1, 1), "2"].each do |scalar|
        expect { v / scalar }.to raise_error(ArgumentError, /finite/)
      end
    end

    it "rejects normalization of a zero vector" do
      expect { vector(0, 0).normalized }.to raise_error(ArgumentError, /zero-length/)
    end

    it "rejects non-finite vector components in every new operation" do
      invalid = vector(Float::INFINITY, 1)
      expect { invalid.magnitude }.to raise_error(ArgumentError, /finite/)
      expect { invalid / 2 }.to raise_error(ArgumentError, /finite/)
      expect { invalid.dot(v) }.to raise_error(ArgumentError, /finite/)
      expect { v.dot(invalid) }.to raise_error(ArgumentError, /finite/)
      expect { invalid.perpendicular }.to raise_error(ArgumentError, /finite/)
      expect { invalid.distance_to(v) }.to raise_error(ArgumentError, /finite/)
      expect { v.distance_to(invalid) }.to raise_error(ArgumentError, /finite/)
    end
  end
end
