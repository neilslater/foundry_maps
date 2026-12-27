# frozen_string_literal: true

require_relative '../../support/woodland_fixture'
require 'foundry_map/mixed_woodland/command'

RSpec.describe FoundryMap::MixedWoodland::Command do
  it 'describes the interface' do
    expect { described_class.run(['--help']) }.to output(/mixed-woodland.*--biome.*required/m).to_stdout
  end

  it 'shows usage for an unknown command' do
    expect { described_class.run(['unknown']) }.to output(/Usage: foundry-map mixed-woodland/).to_stderr
  end

  it 'lists all missing flags and points to help', :aggregate_failures do
    message = /--config, --biome, --image, --background-src, --scene\nRun foundry-map mixed-woodland --help/
    expect { expect(described_class.run(['mixed-woodland'])).to eq(1) }.to output(message).to_stderr
  end

  it 'names only the missing flags when given some inputs' do
    args = %w[mixed-woodland --config x --biome y --image z --scene s]
    expect { described_class.run(args) }.to output(/missing argument: --background-src\n/).to_stderr
  end

  it 'reports an input error after parsing all required flags' do
    args = %w[mixed-woodland --config x --biome y --image z --scene s --background-src u]
    allow(FoundryMap::MixedWoodland).to receive(:new).and_raise(ArgumentError, 'invalid configuration')
    expect { described_class.run(args) }.to output("foundry-map: invalid configuration\n").to_stderr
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
