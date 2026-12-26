# frozen_string_literal: true

# Self-contained synthetic park with an oak and a fern.
module WoodlandFixture
  def self.texture
    @texture ||= Magick::Image.new(2400, 2400) { |i| i.background_color = '#6a7550' }.to_blob { |i| i.format = 'PNG' }
  end

  def path(name)
    File.join(@root, name)
  end

  def write_data(name, data)
    File.binwrite(path(name), data)
    { 'path' => name, 'sha256' => Digest::SHA256.hexdigest(data) }
  end

  def save(name, doc)
    write_data(name, JSON.generate(doc))
    path(name)
  end

  def read(name)
    JSON.parse(File.binread(path(name)))
  end

  def png(name, image)
    write_data(name, image.to_blob { |settings| settings.format = 'PNG' })
  end

  def artwork(size)
    art = make_image(width: size, height: size, color: 'transparent')
    patch = make_image(width: size / 2, height: size / 2, color: '#228822')
    art.composite!(patch, size / 4, size / 4, Magick::OverCompositeOp)
  end

  def mask(size)
    image = FoundryMap::MixedWoodland::Raster.gray(size, "\xff".b * (size**2))
    png("mask-#{size}.png", image)
  end

  def variant(id)
    { 'id' => id, 'revision' => '1', 'provenance' => 'spec', 'image' => png('oak.png', artwork(200)),
      'width_squares' => 2, 'native_pixels_per_square' => 100, 'placement_masks' => { 'ground-claim' => mask(40) } }
  end

  def ring
    points = [[80, 80], [80, 120], [120, 120], [120, 80]]
    points.zip(points.rotate).map do |a, b|
      FoundryMap::WallSegment.impassable_terrain(c: a + b).to_h.except('_id')
    end
  end

  def types
    oak = variant('oak-1').merge('walls' => write_data('ring.json', JSON.generate(ring)), 'difficulty' => mask(20))
    fern = variant('fern-1').merge('shadow_source' => mask(200), 'anchor' => [95, 100])
    [{ 'id' => 'oak', 'render_layer' => 'canopy', 'density_per_100_squares' => 0.25, 'casts_shade' => true,
       'variants' => [oak] },
     { 'id' => 'fern', 'render_layer' => 'undergrowth', 'density_per_100_squares' => 0.5, 'light_preference' => -1,
       'variants' => [fern] }]
  end

  def materials
    texture = { 'image' => write_data('texture.png', WoodlandFixture.texture), 'provenance' => 'spec' }
    { 'ground' => texture, 'path' => texture.merge('texture_fraction' => 0.2, 'floor_offset_8bit' => -9),
      'grass' => { 'coverage' => 0.13, 'light_preference' => 0.8 },
      'difficulty_overlay' => { 'image' => png('marker.png', artwork(100)), 'provenance' => 'spec' },
      'object_shadow' => { 'color' => '#182018', 'opacity' => 0.55, 'spread_fraction' => 0.044,
                           'sigma_fraction' => 0.072,
                           'minimum_spread_squares' => 0.05, 'minimum_sigma_squares' => 0.09 } }
  end

  def manifest
    layers = %w[ground-claim low-foliage high-foliage]
    { 'format' => 'local/forest-study@2', 'id' => File.basename(@root), 'revision' => '1',
      'algorithm' => 'forest-path-study-2', 'materials' => materials, 'object_types' => types,
      'render_layers' => %w[ground-object undergrowth canopy].map { |id| { 'id' => id } },
      'placement' => { 'layers' => layers.map { |id| { 'id' => id } },
                       'disallow_overlap' => layers.zip(layers) } }
  end
end

RSpec.shared_context 'with woodland files' do
  include WoodlandFixture

  around do |example|
    Dir.mktmpdir('woodland') do |dir|
      @root = File.realpath(dir)
      example.run
    end
  end

  let(:config) { File.expand_path('../../examples/mixed-woodland.json', __dir__) }
  let(:doc) { manifest }
  let(:biome) { save('biome.json', doc) }
end
