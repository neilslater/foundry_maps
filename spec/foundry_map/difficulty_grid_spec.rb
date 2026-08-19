# frozen_string_literal: true

RSpec.describe FoundryMap::DifficultyGrid do
  let(:quantum) { Magick::QuantumRange }

  describe ".reduce" do
    it "uses strict block-mean comparison at the exact 50 percent boundary" do
      exact_half = raster_mask([[quantum / 2, (quantum / 2) + 1]])
      above_half = raster_mask([[quantum / 2, (quantum / 2) + 2]])

      expect(described_class.reduce(mask: exact_half, block_width: 2, block_height: 1,
                                    threshold: 0.5).difficult?(0, 0)).to be(false)
      expect(described_class.reduce(mask: above_half, block_width: 2, block_height: 1,
                                    threshold: 0.5).difficult?(0, 0)).to be(true)
    end

    it "preserves explicit row and column dimensions and row-major order" do
      mask = raster_mask([
                           [quantum, quantum, 0, 0],
                           [quantum, quantum, 0, 0],
                           [0, 0, quantum, quantum],
                           [0, 0, quantum, quantum]
                         ])
      grid = described_class.reduce(mask:, block_width: 2, block_height: 2, threshold: 0.5)

      expect([grid.width, grid.height]).to eq([2, 2])
      expect(grid.to_a).to eq([[true, false], [false, true]])
    end

    it "reduces continuous sources only after maximum composition" do
      left = raster_mask([[quantum, 0], [0, 0]])
      right = raster_mask([[0, quantum], [0, 0]])
      combined = left.maximum(right, offset: [0, 0])
      grid = described_class.reduce(mask: combined, block_width: 2, block_height: 2, threshold: 0.4)

      expect(grid.difficult?(0, 0)).to be(true)
      expect(left.value_at(1, 0)).to eq(0.0)
    end

    it "returns defensive Boolean rows" do
      grid = described_class.reduce(mask: raster_mask([[quantum]]), block_width: 1, block_height: 1,
                                    threshold: 0.5)
      rows = grid.to_a
      rows[0][0] = false
      rows << [false]
      expect(grid.to_a).to eq([[true]])
    end

    it "rejects unsupported masks and invalid block dimensions" do
      expect do
        described_class.reduce(mask: Object.new, block_width: 1, block_height: 1, threshold: 0.5)
      end.to raise_error(ArgumentError, /mask/)

      mask = raster_mask([[0]])
      [0, -1, 1.5].each do |size|
        expect { described_class.reduce(mask:, block_width: size, block_height: 1, threshold: 0.5) }
          .to raise_error(ArgumentError, /block_width/)
        expect { described_class.reduce(mask:, block_width: 1, block_height: size, threshold: 0.5) }
          .to raise_error(ArgumentError, /block_height/)
      end
    end

    it "rejects non-divisible source dimensions" do
      mask = raster_mask([[0, 0, 0], [0, 0, 0]])
      expect { described_class.reduce(mask:, block_width: 2, block_height: 2, threshold: 0.5) }
        .to raise_error(ArgumentError, /divisible/)
    end

    it "rejects invalid thresholds" do
      mask = raster_mask([[0]])
      [-0.1, 1.1, Float::INFINITY, Float::NAN, Complex(1, 0), "0.5"].each do |threshold|
        expect { described_class.reduce(mask:, block_width: 1, block_height: 1, threshold:) }
          .to raise_error(ArgumentError, /threshold/)
      end
    end
  end

  describe "#difficult?" do
    it "raises IndexError for out-of-range and non-integer coordinates" do
      grid = described_class.reduce(mask: raster_mask([[0]]), block_width: 1, block_height: 1, threshold: 0.5)
      [[-1, 0], [1, 0], [0, -1], [0, 1], [0.5, 0]].each do |x, y|
        expect { grid.difficult?(x, y) }.to raise_error(IndexError, /outside/)
      end
    end
  end
end
