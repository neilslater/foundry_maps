# frozen_string_literal: true

RSpec.describe FoundryMap::MixedWoodland::Native do
  let(:meeting) { [0.3, 0.5, 0.1] }

  def branch(bearing, width: 1, wind: 85)
    [bearing, width, wind] + Array.new(16, 0.6)
  end

  describe '.layout' do
    it 'rejects a truncated branch before reading samples' do
      expect { described_class.layout(meeting + [1]) }.to raise_error(ArgumentError, 'invalid branch data')
    end

    it 'rejects more than six arms' do
      expect { described_class.layout(meeting + (branch(0) * 7)) }.to raise_error(ArgumentError, 'invalid branch data')
    end

    it 'rejects non-numeric values' do
      expect { described_class.layout([nil, 0, 0]) }.to raise_error(ArgumentError, 'number required')
    end

    it 'rejects non-finite samples before computing grid indices' do
      expect { described_class.layout([0, Float::NAN, 0]) }.to raise_error(ArgumentError, 'number outside range')
    end

    it 'enforces the bearing gap between consecutive arms' do
      data = meeting + branch(20) + branch(39)
      expect { described_class.layout(data) }.to raise_error(ArgumentError, 'invalid bearing gap')
    end

    it 'enforces the bearing gap across north' do
      data = meeting + branch(5) + branch(350)
      expect { described_class.layout(data) }.to raise_error(ArgumentError, 'invalid bearing gap')
    end

    it 'replays blended high-wind curves, draw counts and masks', :aggregate_failures do
      data = meeting + branch(45)
      result = described_class.layout(data)
      expect([result.first, result[2].first.first]).to eq([nil, 7])
      expect(result.last.first).to eq(result[4])
      expect(described_class.layout(data)).to eq(result)
    end

    def windy_layout(seed, bearings)
      random = Random.new(seed)
      data = Array.new(3) { random.rand }
      bearings.each { |angle| data.concat([angle, 3, 100], Array.new(16) { random.rand }) }
      described_class.layout(data)
    end

    [
      [0, [0, 20, 40, 60, 80, 100], 'rejoin'],
      [2, [0, 20], 'curvature'],
      [3, [0, 22, 44], 'crossing'],
      [8, [0, 22, 44], 'entrance'],
      [9, [0, 22, 44], 'pocket']
    ].each do |seed, bearings, reason|
      it "reports #{reason} with diagnostics and no usable masks", :aggregate_failures do
        result = windy_layout(seed, bearings)
        expect(result.first).to eq(reason)
        expect(result[2].size).to eq(bearings.size)
        expect(result.last).to be_empty
      end
    end

    it 'smooths a shared approach between unequal arms', :aggregate_failures do
      data = meeting + branch(0, wind: 100) + branch(20, width: 3, wind: 100)
      error, _, _, iterations, _, clearing = described_class.layout(data)
      expect(error).to be_nil
      expect(iterations).to be_positive
      expect(clearing.count("\xff".b)).to be_positive
    end
  end

  describe '.grass' do
    let(:empty) { "\0" * (800 * 800) }
    let(:blocked) { "\xff".b * (800 * 800) }

    it 'requires full 800-square fields' do
      expect do
        described_class.grass(1, [empty, empty, ''], [0, 1])
      end.to raise_error(ArgumentError, 'incorrect raster size')
    end

    it 'keeps a fully blocked field transparent at full coverage' do
      pixels = described_class.grass(1, [empty, blocked, empty], [0, 1])
      expect(pixels.count("^\0")).to eq(0)
    end

    it 'paints only the unblocked corner at full coverage', :aggregate_failures do
      blocked.setbyte(0, 0)
      pixels = described_class.grass(1, [empty, blocked, empty], [0, 1])
      expect(pixels.getbyte(3)).to be_positive
      expect(pixels.getbyte((5 * 4) + 3)).to eq(0)
    end
  end

  describe '.wear' do
    it 'rejects a greyscale field in an RGB slot' do
      expect { described_class.wear(["\0" * (4000**2)], [0, 0]) }.to raise_error(ArgumentError, 'incorrect raster size')
    end

    it 'requires a single-channel depth field after the four RGB planes' do
      fields = ["\0" * ((4000**2) * 3)] * 5
      expect { described_class.wear(fields, [1, 0]) }.to raise_error(ArgumentError, 'incorrect raster size')
    end
  end
end
