# frozen_string_literal: true

require_relative '../../support/woodland_fixture'
require 'foundry_map/mixed_woodland/command'

RSpec.describe FoundryMap::MixedWoodland::Command do
  it 'describes the interface' do
    expect { described_class.run(['--help']) }.to output(/mixed-woodland.*--biome/m).to_stdout
  end

  %w[unknown mixed-woodland].each do |name|
    it "reports missing options for #{name}" do
      expect { described_class.run([name]) }.to output(/foundry-map/).to_stderr
    end
  end

  it 'rejects stray arguments' do
    expect { described_class.run(%w[mixed-woodland extra]) }.to output(/Unexpected/).to_stderr
  end

  it 'forwards named outputs and overwrite permission', :aggregate_failures do
    args = %w[mixed-woodland --config x --biome y --image z --scene s --background-src u --overwrite]
    generator = instance_double(FoundryMap::MixedWoodland, generate: {})
    allow(FoundryMap::MixedWoodland).to receive(:new).with(config: 'x', biome: 'y').and_return(generator)
    expect(described_class.run(args)).to eq(0)
    expect(generator).to have_received(:generate).with(image: 'z', scene: 's', background_src: 'u', overwrite: true)
  end
end
