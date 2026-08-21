# frozen_string_literal: true

require 'tmpdir'

RSpec.describe FoundryMap::Map do
  def img(width, height, colorspace: Magick::RGBColorspace)
    Magick::Image.new(width, height) { |i| i.background_color = 'transparent' }.tap do |im|
      im.alpha(Magick::ActivateAlphaChannel)
      im.colorspace = colorspace
    end
  end

  def graphic(width, height, colorspace: Magick::RGBColorspace)
    FoundryMap::Graphic.new(img(width, height, colorspace:))
  end

  let(:fixtures_base) { File.join(__dir__, '../fixtures/maps/forest') }

  def image_only_map
    Dir.mktmpdir do |directory|
      base = File.join(directory, 'map')
      graphic(100, 100).save("#{base}_graphic_base.png")
      described_class.load(base)
    end
  end

  def build_map
    described_class.new(
      walls: [FoundryMap::WallSegment.new(c: [0, 0, 50, 0]), FoundryMap::WallSegment.new(c: [50, 0, 50, 50])],
      graphics: { surface: graphic(300, 300) },
      categories: { difficult: graphic(30, 30, colorspace: Magick::GRAYColorspace) },
      exclusion: { spacing: graphic(60, 60, colorspace: Magick::GRAYColorspace) }
    )
  end

  def with_map_round_trip
    map = build_map
    Dir.mktmpdir do |directory|
      base = File.join(directory, 'forest')
      map.save(base)
      yield map, described_class.load(base), base
    end
  end

  it 'rejects a base path with no graphics' do
    Dir.mktmpdir do |tmp|
      expect { described_class.load(File.join(tmp, 'missing')) }.to raise_error(/No graphics found/)
    end
  end

  it 'loads an image-only map without walls' do
    expect(image_only_map.instance_variable_get(:@walls)).to be_empty
  end

  context 'when loading 300x300 fixtures' do
    it 'loads existing files and validates dimensions and colorspaces' do
      map = described_class.load(fixtures_base)
      actual = [
        map.class,
        map.base_dimensions,
        map.category_dimensions.nil? || map.category_dimensions == [30, 30],
        map.exclusion_dimensions.nil? || map.exclusion_dimensions == [60, 60]
      ]
      expect(actual).to eq([described_class, [300, 300], true, true])
    end
  end

  context 'when saving and loading a round trip' do
    it 'persists only the present layer files' do
      with_map_round_trip do |_map, _loaded, base|
        suffixes = %w[walls.json graphic_surface.png category_difficult.png exclusion_spacing.png
                      graphic_walls.png graphic_top.png exclusion_structure.png]
        expect(suffixes.map { |suffix| File.exist?("#{base}_#{suffix}") })
          .to eq([true, true, true, true, false, false, false])
      end
    end

    it 'reloads dimensions and walls equivalently' do
      with_map_round_trip do |map, loaded, _base|
        actual = [loaded.base_dimensions, loaded.category_dimensions, loaded.exclusion_dimensions,
                  loaded.instance_variable_get(:@walls).map(&:to_h)]
        expect(actual).to eq([[300, 300], [30, 30], [60, 60], map.instance_variable_get(:@walls).map(&:to_h)])
      end
    end

    it 'reloads saved layer images equivalently' do
      with_map_round_trip do |map, loaded, _base|
        actual = [loaded.instance_variable_get(:@graphics)[:surface],
                  loaded.instance_variable_get(:@categories)[:difficult],
                  loaded.instance_variable_get(:@exclusion)[:spacing]]
        expected = [map.instance_variable_get(:@graphics)[:surface],
                    map.instance_variable_get(:@categories)[:difficult],
                    map.instance_variable_get(:@exclusion)[:spacing]].map { |image| be_image_like(image) }
        expect(actual).to match(expected)
      end
    end
  end
end
