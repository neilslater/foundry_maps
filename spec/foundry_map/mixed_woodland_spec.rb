# frozen_string_literal: true

require 'logger'
require_relative '../support/woodland_fixture'
require 'foundry_map/mixed_woodland/command'

RSpec.describe FoundryMap::MixedWoodland do
  subject(:generator) { described_class.new(config:, biome:, logger: Logger.new(nil)) }

  include_context 'with woodland files'

  let(:outputs) do
    { image: path('map.webp'), scene: path('scene.json'), background_src: 'maps/test.webp',
      difficulty_image: path('tile.webp'), difficulty_src: 'maps/tile.webp', metadata: path('record.json') }
  end

  def verify_scene(scene, record)
    expect(scene['name']).to eq('Woodland Junction')
    expect(scene.dig('background', 'src')).to eq('maps/test.webp')
    expect(scene['tiles'].fetch(0)).to include('alpha' => 0.4, 'texture' => include('src' => 'maps/tile.webp'))
    verify_counts(scene, record)
  end

  def verify_counts(scene, record)
    expect(scene['walls'].map { |wall| wall['_id'] }.uniq.size).to eq(16)
    expect(record).to include('status' => 'success', 'wall_count' => 16)
    expect(record['objects'].size).to eq(11)
  end

  def verify_overlay(grid)
    image = Magick::Image.read(path('tile.webp')).first
    expect(image.format).to eq('WEBP')
    alpha = image.sample(40, 40).export_pixels(0, 0, 40, 40, 'A')
    expect(alpha.map(&:positive?)).to eq(grid.flatten)
  end

  def generate_public_pack
    doc.merge!('format' => 'foundry-map/woodland-biome@1', 'algorithm' => 'mixed-woodland@1')
    result = generator.generate(**outputs, debug_dir: path('debug'))
    expect(result[:biome]).to eq(described_class.validate(biome:, config:))
    result
  end

  it 'writes new media, aligned terrain markers, debug masks and a matching Scene', :aggregate_failures do
    result = generate_public_pack
    verify_scene(read('scene.json'), read('record.json'))
    verify_overlay(result[:difficulty])
    expect(Dir.children(result[:debug])).to match_array(%w[arm-0.png arm-1.png arm-2.png corridor.png clearing.png])
    expect(Digest::SHA256.file(outputs[:image]).hexdigest).to eq(result.dig(:image, :sha256))
  end

  it 'writes only a background and Scene without paths or an overlay', :aggregate_failures do
    doc['object_types'].each { |type| type['density_per_100_squares'] = 0.001 }
    doc['materials'].delete_if { |key, _| %w[grass difficulty_overlay].include?(key) }
    result = empty_map
    expect(result[:warnings]).to include(/No objects/)
    expect(read('scene.json').values_at('walls', 'tiles')).to eq([[], []])
  end

  def empty_map
    forest = save('forest.json', JSON.parse(File.read(config)).merge('branches' => []))
    generator = described_class.new(config: forest, biome:, logger: Logger.new(nil))
    generator.generate(**outputs.slice(:image, :scene, :background_src))
  end

  it 'refuses missing marker destinations', :aggregate_failures do
    expect { generator.generate(**outputs.except(:difficulty_src)) }.to raise_error(ArgumentError, /difficulty/)
    expect(read('record.json')).to include('status' => 'failed', 'phase' => 'validation')
    expect(File).not_to exist(outputs[:scene])
  end

  it 'protects an output from creation as a diagnostics folder' do
    expect { generator.generate(**outputs, debug_dir: path('map.webp/sub')) }.to raise_error(ArgumentError, /alias/)
  end

  it 'emits a validation diagnostic for a missing biome', :aggregate_failures do
    missing = described_class.new(config:, biome: path('absent'))
    expect do
      expect { missing.generate(**outputs) }.to raise_error(ArgumentError, /absent/)
    end.to output(/validation failed/).to_stderr
    expect(read('record.json')).to include('status' => 'failed')
  end

  it 'refuses the same source twice' do
    expect do
      generator.generate(**outputs, difficulty_src: outputs[:background_src])
    end.to raise_error(ArgumentError, /duplicate/)
  end

  it 'requires a non-blank media source' do
    expect { generator.generate(**outputs, background_src: ' ') }.to raise_error(ArgumentError, /missing/)
  end

  it 'protects the pack files even with overwrite permission' do
    expect do
      generator.generate(**outputs, image: path('oak.png'), overwrite: true)
    end.to raise_error(ArgumentError, /alias/)
  end

  it 'rejects malformed packs before generation' do
    File.write(biome, '{')
    expect { generator.generate(**outputs) }.to raise_error(ArgumentError, /biome.json/)
  end

  it 'reports all exhausted attempts and marks partial diagnostics', :aggregate_failures do
    failure = described_class::Exhausted.new([{ error: 'crossing' }])
    allow(described_class::Layout).to receive(:new).and_raise(failure)
    expect { generator.generate(**outputs, debug_dir: path('debug')) }.to raise_error(failure)
    expect(read('record.json')['attempts']).to eq([{ 'error' => 'crossing' }])
    expect(Dir.glob(path('debug/*/incomplete')).size).to eq(1)
  end
end
