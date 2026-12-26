# frozen_string_literal: true

require_relative '../../support/woodland_fixture'
require_relative '../../acceptance/paths'

RSpec.describe FoundryMap::MixedWoodland::Layout do
  include_context 'with woodland files'

  def layout(triples, seed = 1)
    file = save('paths.json', Paths.configuration(seed, triples))
    described_class.new(FoundryMap::MixedWoodland::Configuration.new(file))
  end

  it 'reserves nothing without branches', :aggregate_failures do
    plan = layout([])
    expect(plan.corridor).to eq("\0" * 640_000)
    expect(plan.attempts.first[:meeting]).to be_nil
    expect(plan.depth).to be_empty
    expect(plan.masks).to be_empty
  end

  it 'draws an unperturbed straight arm at zero' do
    expect(layout([[0, 1, 0]]).attempts.first[:arms].first).to include(slide: 0, lateral: 0)
  end

  it 'joins even the sharpest equal-style hairpin without a clearing' do
    expect(layout([[350, 3, 0], [10, 3, 0]]).clearing).to eq("\0" * 640_000)
  end

  def reversed
    data = JSON.parse(File.read(config))
    data['branches'].reverse!
    described_class.new(FoundryMap::MixedWoodland::Configuration.new(save('paths.json', data)))
  end

  it 'repeats the final junction and bends for a reversed declaration', :aggregate_failures do
    original = described_class.new(FoundryMap::MixedWoodland::Configuration.new(config))
    other = reversed
    expect(other.attempts).to eq(original.attempts)
    expect(other.corridor == original.corridor).to be(true)
    expect(other.clearing.count("\xff".b)).to be_positive
  end

  it 'records the reason for every whole-layout retry', :aggregate_failures do
    expect { layout(Paths::TOPOLOGY['T13'], 3) }.to raise_error(FoundryMap::MixedWoodland::Exhausted) do |error|
      expect(error.attempts.map { |row| row[:error] }).to match(Array.new(20, a_kind_of(String)))
    end
  end
end
