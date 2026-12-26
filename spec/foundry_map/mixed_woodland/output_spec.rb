# frozen_string_literal: true

require_relative '../../support/woodland_fixture'

RSpec.describe FoundryMap::MixedWoodland::Output do
  subject(:output) { described_class.new(paths, record) }

  include_context 'with woodland files'

  let(:record) { { config: { 'scene_name' => 'Scene' }, background_src: 'test.webp' } }
  let(:paths) { { scene: path('scene.json'), image: path('test.webp') } }
  let(:planting) { instance_double(FoundryMap::MixedWoodland::Planting, objects: []) }

  it 'rejects a damaged staged JSON file' do
    allow(File).to receive(:binread).with(paths[:scene]).and_return('{}')
    expect { output.documents(planting) }.to raise_error(FoundryMap::Error, /Invalid/)
  end

  it 'rejects a valid WebP of the wrong dimensions' do
    composition = instance_double(FoundryMap::MixedWoodland::Composition, grid: [], draw: make_image)
    expect { output.render(composition, nil) }.to raise_error(FoundryMap::Error, /invalid WebP/)
  end

  it 'rejects unreadable staged media' do
    composition = instance_double(FoundryMap::MixedWoodland::Composition, grid: [], draw: make_image)
    allow(File).to receive(:binread).with(paths[:image]).and_return('broken')
    expect { output.render(composition, nil) }.to raise_error(Magick::ImageMagickError)
  end
end
