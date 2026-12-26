# frozen_string_literal: true

require_relative '../support/woodland_fixture'

RSpec.describe FoundryMap::MixedWoodland, '.validate' do
  include_context 'with woodland files'

  let(:oak) { doc['object_types'].first['variants'].first }

  it 'returns the trial identity and resource digests without requiring a configuration', :aggregate_failures do
    identity = described_class.validate(biome:)
    expect(identity).to eq(described_class::Biome.new(biome).identity)
    expect(identity).to include('id' => doc['id'], 'algorithm' => 'forest-path-study-2')
    expect(identity['resources']).to include('ring.json' => oak.dig('walls', 'sha256'))
  end

  it 'checks both inputs without laying out a map or creating output', :aggregate_failures do
    original = Dir.children(File.dirname(biome)).sort
    allow(described_class::Layout).to receive(:new).and_call_original
    described_class.validate(biome:, config:)
    expect(described_class::Layout).not_to have_received(:new)
    expect(Dir.children(File.dirname(biome)).sort).to eq(original)
  end

  def diagnostic(format, algorithm)
    include(biome, format.inspect, algorithm.inspect, FoundryMap::VERSION,
            'foundry-map/woodland-biome@1 with mixed-woodland@1',
            'local/forest-study@2 with forest-path-study-2', 'Install a compatible pack')
  end

  [
    %w[foundry-map/woodland-biome@1 forest-path-study-2],
    %w[local/forest-study@2 mixed-woodland@1],
    %w[unknown unknown],
    [nil, nil]
  ].each do |format, algorithm|
    it "rejects #{format.inspect} with #{algorithm.inspect} and identifies compatible pairs" do
      doc.merge!('format' => format, 'algorithm' => algorithm)
      expect { described_class.validate(biome:) }.to raise_error(ArgumentError, diagnostic(format, algorithm))
    end
  end

  it 'checks the optional config with the generator reader' do
    bad = save('bad.json', JSON.load_file(config).merge('format' => 'old'))
    expect { described_class.validate(biome:, config: bad) }
      .to raise_error(ArgumentError, %r{bad.json.*old.*foundry-map/mixed-woodland-config@1})
  end

  it 'reports the missing manifest path' do
    expect { described_class.validate(biome: path('missing.json')) }.to raise_error(ArgumentError, /missing.json/)
  end

  it 'reports an unreadable config before reading the pack' do
    expect { described_class.validate(biome: path('no-pack'), config: path('no-config')) }
      .to raise_error(ArgumentError, /no-config/)
  end

  it 'locates a missing resource even in a variant that would never be placed' do
    fern = doc['object_types'].last
    fern['density_per_100_squares'] = 0.001
    fern['variants'].first['image']['path'] = 'absent.png'
    expect { described_class.validate(biome:) }.to raise_error(ArgumentError, /biome.json.*fern-1.*absent.png.*Restore/)
  end

  it 'checks image bytes even with a matching digest' do
    oak['image'] = write_data('bad.png', 'not a PNG')
    expect { described_class.validate(biome:) }.to raise_error(ArgumentError, /oak-1.*bad.png.*expected PNG.*Restore/)
  end

  it 'identifies a mask with the wrong checksum' do
    oak['difficulty']['sha256'] = '0' * 64
    expect { described_class.validate(biome:) }.to raise_error(ArgumentError, /oak-1.*mask-20.*checksum.*Restore/)
  end

  it 'validates the wall geometry' do
    oak['walls'] = write_data('empty.json', '[]')
    expect { described_class.validate(biome:) }.to raise_error(ArgumentError, /oak-1.*empty.json.*wall ring.*Restore/)
  end
end
