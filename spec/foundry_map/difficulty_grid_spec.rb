# frozen_string_literal: true

RSpec.describe FoundryMap::DifficultyGrid do
  let(:quantum) { Magick::QuantumRange }

  def difficult_cell?(mask)
    described_class.reduce(mask:, block_width: 2, block_height: 1, threshold: 0.5).difficult?(0, 0)
  end

  describe '.reduce' do
    it 'uses strict block-mean comparison at the exact 50 percent boundary' do
      exact_half = raster_mask([[quantum / 2, (quantum / 2) + 1]])
      above_half = raster_mask([[quantum / 2, (quantum / 2) + 2]])
      expect([exact_half, above_half].map { |mask| difficult_cell?(mask) }).to eq([false, true])
    end

    it 'preserves explicit row and column dimensions and row-major order' do
      mask = raster_mask([
                           [quantum, quantum, 0, 0],
                           [quantum, quantum, 0, 0],
                           [0, 0, quantum, quantum],
                           [0, 0, quantum, quantum]
                         ])
      grid = described_class.reduce(mask:, block_width: 2, block_height: 2, threshold: 0.5)

      expect([grid.width, grid.height, grid.to_a]).to eq([2, 2, [[true, false], [false, true]]])
    end

    it 'reduces continuous sources only after maximum composition' do
      left = raster_mask([[quantum, 0], [0, 0]])
      right = raster_mask([[0, quantum], [0, 0]])
      combined = left.maximum(right, offset: [0, 0])
      grid = described_class.reduce(mask: combined, block_width: 2, block_height: 2, threshold: 0.4)

      expect([grid.difficult?(0, 0), left.value_at(1, 0)]).to eq([true, 0.0])
    end

    it 'returns defensive Boolean rows' do
      grid = described_class.reduce(mask: raster_mask([[quantum]]), block_width: 1, block_height: 1,
                                    threshold: 0.5)
      rows = grid.to_a
      rows[0][0] = false
      rows << [false]
      expect(grid.to_a).to eq([[true]])
    end

    it 'rejects unsupported masks' do
      expect do
        described_class.reduce(mask: Object.new, block_width: 1, block_height: 1, threshold: 0.5)
      end.to raise_error(ArgumentError, /mask/)
    end

    [0, -1, 1.5].product(%i[block_width block_height]).each do |size, dimension|
      it "rejects #{size.inspect} for #{dimension}" do
        mask = raster_mask([[0]])
        dimensions = { block_width: 1, block_height: 1 }.merge(dimension => size)
        expect { described_class.reduce(mask:, threshold: 0.5, **dimensions) }
          .to raise_error(ArgumentError, /#{dimension}/)
      end
    end

    it 'rejects non-divisible source dimensions' do
      mask = raster_mask([[0, 0, 0], [0, 0, 0]])
      expect { described_class.reduce(mask:, block_width: 2, block_height: 2, threshold: 0.5) }
        .to raise_error(ArgumentError, /divisible/)
    end

    it 'rejects invalid thresholds' do
      mask = raster_mask([[0]])
      [-0.1, 1.1, Float::INFINITY, Float::NAN, Complex(1, 0), '0.5'].each do |threshold|
        expect { described_class.reduce(mask:, block_width: 1, block_height: 1, threshold:) }
          .to raise_error(ArgumentError, /threshold/)
      end
    end
  end

  describe '#difficult?' do
    it 'raises IndexError for out-of-range and non-integer coordinates' do
      grid = described_class.reduce(mask: raster_mask([[0]]), block_width: 1, block_height: 1, threshold: 0.5)
      [[-1, 0], [1, 0], [0, -1], [0, 1], [0.5, 0]].each do |x, y|
        expect { grid.difficult?(x, y) }.to raise_error(IndexError, /outside/)
      end
    end
  end
end
