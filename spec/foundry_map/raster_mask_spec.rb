# frozen_string_literal: true

RSpec.describe FoundryMap::RasterMask do
  let(:quantum) { Magick::QuantumRange }

  describe ".blank" do
    it "creates an opaque black zero-valued greyscale mask" do
      mask = described_class.blank(width: 3, height: 2)
      expect([mask.width, mask.height]).to eq([3, 2])
      expect(mask.value_at(2, 1)).to eq(0.0)
      expect(mask).not_to be_occupied(0, 0)
    end

    it "rejects non-positive and non-Integer dimensions" do
      expect { described_class.blank(width: 0, height: 1) }.to raise_error(ArgumentError, /width/)
      expect { described_class.blank(width: 1, height: -1) }.to raise_error(ArgumentError, /height/)
      expect { described_class.blank(width: 1.5, height: 1) }.to raise_error(ArgumentError, /width/)
    end
  end

  describe "construction and access" do
    it "copies Magick::Image and Graphic sources" do
      source = greyscale_image([[quantum]])
      image_mask = described_class.new(source)
      graphic_mask = described_class.new(FoundryMap::Graphic.new(source))
      source.import_pixels(0, 0, 1, 1, "I", [0])

      expect(image_mask.value_at(0, 0)).to eq(1.0)
      expect(graphic_mask.value_at(0, 0)).to eq(1.0)
    end

    it "rejects unsupported and non-greyscale sources" do
      expect { described_class.new(Object.new) }.to raise_error(ArgumentError, /source/)
      expect { described_class.new(make_image) }.to raise_error(ArgumentError, /GRAYColorspace/)
    end

    it "returns decoded normalized intensity" do
      mask = raster_mask([[0, quantum / 4, quantum]])
      expect(mask.value_at(0, 0)).to eq(0.0)
      expect(mask.value_at(1, 0)).to be_within(1.0 / quantum).of(0.25)
      expect(mask.value_at(2, 0)).to eq(1.0)
    end

    it "raises IndexError outside integer mask coordinates" do
      mask = described_class.blank(width: 2, height: 2)
      [[-1, 0], [2, 0], [0, -1], [0, 2], [0.5, 0]].each do |x, y|
        expect { mask.value_at(x, y) }.to raise_error(IndexError, /outside/)
      end
    end

    it "uses an inclusive configurable occupancy threshold" do
      sample = quantum / 3
      mask = raster_mask([[sample - 1, sample, sample + 1]])
      threshold = sample.to_f / quantum
      expect(mask.occupied?(0, 0, threshold:)).to be(false)
      expect(mask.occupied?(1, 0, threshold:)).to be(true)
      expect(mask.occupied?(2, 0, threshold:)).to be(true)
    end

    it "rejects invalid occupancy thresholds" do
      mask = described_class.blank(width: 1, height: 1)
      [-0.1, 1.1, Float::NAN, Float::INFINITY, Complex(1, 0), "0.5"].each do |threshold|
        expect { mask.occupied?(0, 0, threshold:) }.to raise_error(ArgumentError, /threshold/)
      end
    end
  end

  describe "#overlaps?" do
    let(:destination) do
      raster_mask([
                    [0, 0, 0, 0],
                    [0, quantum, 0, 0],
                    [0, 0, 0, quantum]
                  ])
    end
    let(:candidate) { raster_mask([[quantum, 0], [0, quantum]]) }

    it "detects shared occupied pixels at integer offsets" do
      expect(destination.overlaps?(candidate, offset: [1, 1])).to be(true)
      expect(destination.overlaps?(candidate, offset: [2, 0])).to be(false)
    end

    it "clips partially outside candidates" do
      expect(destination.overlaps?(candidate, offset: [-1, 0])).to be(false)
      expect(destination.overlaps?(candidate, offset: [3, 2])).to be(true)
    end

    it "treats fully outside candidates as non-overlapping" do
      expect(destination.overlaps?(candidate, offset: [4, 0])).to be(false)
      expect(destination.overlaps?(candidate, offset: [-2, -2])).to be(false)
    end

    it "applies the requested threshold to both masks" do
      low = raster_mask([[quantum / 4]])
      expect(low.overlaps?(low, offset: [0, 0], threshold: 0.2)).to be(true)
      expect(low.overlaps?(low, offset: [0, 0], threshold: 0.3)).to be(false)
    end

    it "rejects invalid candidates and offsets" do
      expect { destination.overlaps?(Object.new, offset: [0, 0]) }.to raise_error(ArgumentError, /candidate/)
      [[0], [0, 0, 0], [0.5, 0], { x: 0, y: 0 }].each do |offset|
        expect { destination.overlaps?(candidate, offset:) }.to raise_error(ArgumentError, /offset/)
      end
    end
  end

  describe "maximum composition" do
    let(:destination) { raster_mask([[1, 5, 3], [4, 0, 2]]) }
    let(:candidate) { raster_mask([[2, 4], [3, 6]]) }

    it "returns an independently owned per-pixel maximum without mutating inputs" do
      result = destination.maximum(candidate, offset: [1, 0])
      expect(result.value_at(0, 0) * quantum).to eq(1.0)
      expect(result.value_at(1, 0) * quantum).to eq(5.0)
      expect(result.value_at(2, 0) * quantum).to eq(4.0)
      expect(result.value_at(1, 1) * quantum).to eq(3.0)
      expect(result.value_at(2, 1) * quantum).to eq(6.0)
      expect(destination.value_at(2, 1) * quantum).to eq(2.0)
      expect(candidate.value_at(1, 1) * quantum).to eq(6.0)
    end

    it "mutates explicitly and clips at canvas edges" do
      returned = destination.maximum!(candidate, offset: [-1, 0])
      expect(returned).to equal(destination)
      expect(destination.value_at(0, 1) * quantum).to eq(6.0)
      expect(destination.value_at(1, 1) * quantum).to eq(0.0)
    end

    it "is a no-op for a fully outside candidate" do
      before = [[destination.value_at(0, 0), destination.value_at(1, 0)]]
      destination.maximum!(candidate, offset: [3, 2])
      expect([destination.value_at(0, 0), destination.value_at(1, 0)]).to eq(before.first)
    end

    it "rejects invalid maximum inputs" do
      expect { destination.maximum!(Object.new, offset: [0, 0]) }.to raise_error(ArgumentError, /candidate/)
      expect { destination.maximum(candidate, offset: [0.5, 0]) }.to raise_error(ArgumentError, /offset/)
    end
  end
end
