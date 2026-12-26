# frozen_string_literal: true

require_relative '../../support/woodland_fixture'

RSpec.describe FoundryMap::FoundryV12::Woodland do
  include_context 'with woodland files'

  { 'move' => -1, 'sight' => 5, 'light' => 1, 'door' => 1, 'extra' => 0 }.each do |key, value|
    it "rejects malformed #{key} settings" do
      rows = ring
      rows.first[key] = value
      expect { described_class.ring(rows, [200, 200]) }.to raise_error(ArgumentError, /invalid/)
    end
  end

  [nil, [1, 2], [1, 2, 1, 2], [1, 2, 3, 4], [1, 2, 3, -1]].each do |coords|
    it "rejects broken ring coordinates #{coords.inspect}" do
      rows = ring
      rows.first['c'] = coords
      expect { described_class.ring(rows, [200, 200]) }.to raise_error(ArgumentError)
    end
  end

  it 'requires consistent movement around the ring' do
    rows = ring
    rows.first['move'] = 0
    expect { described_class.ring(rows, [200, 200]) }.to raise_error(ArgumentError, /mixed/)
  end

  it 'requires at least three edges' do
    expect { described_class.ring([], [200, 200]) }.to raise_error(ArgumentError, /ring/)
  end

  it 'omits the tile for unmarked maps' do
    expect(described_class.scene('A', [], 'a.webp', nil)['tiles']).to be_empty
  end
end
