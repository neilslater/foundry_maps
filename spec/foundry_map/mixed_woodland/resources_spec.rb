# frozen_string_literal: true

require_relative '../../support/woodland_fixture'

RSpec.describe FoundryMap::MixedWoodland::Resources do
  subject(:resources) { described_class.new(path('manifest')) }

  include_context 'with woodland files'

  ['missing.png', '/a', '../a', 'foo/./a', 'a//b', 'file:x'].each do |name|
    it "rejects #{name}" do
      ref = { 'path' => name, 'sha256' => 'a' }
      expect { resources.image(ref, :art) }.to raise_error(ArgumentError, /path/)
    end
  end

  it 'refuses a symlinked resource' do
    File.symlink(config, path('link'))
    ref = { 'path' => 'link', 'sha256' => 'a' }
    expect { resources.image(ref, :art) }.to raise_error(ArgumentError, /symlink/)
  end

  it 'refuses a symlinked manifest' do
    File.symlink(config, path('manifest'))
    expect { resources }.to raise_error(ArgumentError, /symlink/)
  end

  it 'rejects invalid image bytes even with matching digest' do
    expect { resources.image(write_data('bad.png', 'bad'), :art) }.to raise_error(ArgumentError, /PNG/)
  end

  it 'rejects a completely empty mask' do
    image = FoundryMap::MixedWoodland::Raster.gray(4, "\0" * 16)
    expect { resources.image(png('empty.png', image), :mask) }.to raise_error(ArgumentError, /empty/)
  end

  it 'rejects alpha in placement masks' do
    expect { resources.image(png('bad.png', artwork(20)), :mask) }.to raise_error(ArgumentError, /opaque/)
  end

  it 'rejects greyscale texture data' do
    expect { resources.image(mask(20), :texture) }.to raise_error(ArgumentError, /sRGB/)
  end

  it 'checks a cached texture when reused as artwork' do
    ref = png('flat.png', make_image)
    resources.image(ref, :texture)
    expect { resources.image(ref, :art) }.to raise_error(ArgumentError, /silhouette/)
  end
end
