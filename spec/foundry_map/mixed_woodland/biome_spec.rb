# frozen_string_literal: true

require_relative '../../support/woodland_fixture'

RSpec.describe FoundryMap::MixedWoodland::Biome do
  subject(:pack) { described_class.new(biome) }

  include_context 'with woodland files'

  let(:oak) { doc['object_types'].first }
  let(:asset) { oak['variants'].first }

  {
    'format' => 2, 'algorithm' => 'next', 'id' => 'other', 'render_layers' => [],
    'placement.disallow_overlap' => [], 'object_types' => [], 'revision' => '',
    'materials.ground.provenance' => ' ', 'materials.object_shadow.color' => 'black',
    'materials.object_shadow.opacity' => -1, 'materials.object_shadow.sigma_fraction' => -0.1,
    'materials.grass.coverage' => 1.01, 'materials.grass.light_preference' => -1.1,
    'materials.path.floor_offset_8bit' => 1.5, 'materials.path.texture_fraction' => 2
  }.each do |key, value|
    it "rejects bad #{key}" do
      keys = key.split('.')
      keys[0...-1].reduce(doc) { |hash, k| hash.fetch(k) }[keys.last] = value
      expect { pack }.to raise_error(ArgumentError, /biome.json/)
    end
  end

  { 'casts_shade' => 'yes', 'light_preference' => 0.5, 'density_per_100_squares' => 0,
    'render_layer' => 'underground', 'variants' => [] }.each do |key, value|
    it "qualifies invalid #{key} with the type id" do
      oak[key] = value
      expect { pack }.to raise_error(ArgumentError, /oak/)
    end
  end

  { 'anchor' => [0], 'width_squares' => 0, 'native_pixels_per_square' => 50,
    'placement_masks' => {}, 'image' => nil, 'provenance' => '' }.each do |key, value|
    it "qualifies invalid #{key} with the variant id" do
      asset[key] = value
      expect { pack }.to raise_error(ArgumentError, /oak-1/)
    end
  end

  it 'verifies unused resources before random selection' do
    oak['variants'] << asset.merge('id' => 'unused', 'image' => asset['image'].merge('sha256' => 'bad'))
    expect { pack }.to raise_error(ArgumentError, /unused.*checksum/)
  end

  it 'requires globally unique variants' do
    asset['id'] = 'fern-1'
    expect { pack }.to raise_error(ArgumentError, /duplicate variant/)
  end

  def relocate
    second = path("other/#{doc['id']}")
    FileUtils.mkdir_p(second)
    FileUtils.cp(Dir.glob(path('*.{png,json}')), second)
    file = File.join(second, 'biome.json')
    File.write(file, JSON.generate(doc.to_a.reverse.to_h))
    file
  end

  it 'keeps identity independent of key order and location' do
    original = pack.identity
    expect(described_class.new(relocate).identity).to eq(original)
  end

  it 'permits unmarked packs without producers', :aggregate_failures do
    oak.delete('casts_shade')
    doc['materials'].delete_if { |key, _| %w[grass difficulty_overlay].include?(key) }
    expect(pack.materials.marker).to be_nil
    expect(pack.materials.grass).to eq('coverage' => 0)
    expect(pack.shade_end).to be_nil
  end

  it 'rejects a non-aligned image' do
    asset['image'] = png('odd.png', artwork(95))
    expect { pack }.to raise_error(ArgumentError, /canvas/)
  end

  it 'rejects a corrupt ring' do
    asset['walls'] = write_data('bad.json', '{')
    expect { pack }.to raise_error(ArgumentError, /walls.*bad.json/)
  end

  it 'rejects incorrect mask dimensions' do
    asset['difficulty'] = mask(100)
    expect { pack }.to raise_error(ArgumentError, /expected \[20, 20\]/)
  end
end
