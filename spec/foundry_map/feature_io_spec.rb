# frozen_string_literal: true

require 'tmpdir'

RSpec.describe FoundryMap::Feature do
  def img(width, height, colorspace: Magick::RGBColorspace)
    Magick::Image.new(width, height) { |i| i.background_color = 'transparent' }.tap do |im|
      im.alpha(Magick::ActivateAlphaChannel)
      im.colorspace = colorspace
    end
  end

  def graphic(width, height, colorspace: Magick::RGBColorspace)
    FoundryMap::Graphic.new(img(width, height, colorspace:))
  end

  let(:fixtures_base) { File.join(__dir__, '../fixtures/features/tree') }

  def image_only_feature
    Dir.mktmpdir do |directory|
      base = File.join(directory, 'feature')
      graphic(100, 100).save("#{base}_graphic_surface.png")
      described_class.load(base)
    end
  end

  def build_feature
    described_class.new(
      walls: [FoundryMap::WallSegment.new(c: [0, 0, 10, 0]), FoundryMap::WallSegment.new(c: [10, 0, 10, 10])],
      graphics: { surface: graphic(100, 100) },
      categories: { difficult: graphic(10, 10, colorspace: Magick::GRAYColorspace) },
      exclusion: { structure: graphic(20, 20, colorspace: Magick::GRAYColorspace) }
    )
  end

  def with_feature_round_trip
    feature = build_feature
    Dir.mktmpdir do |directory|
      base = File.join(directory, 'tree')
      feature.save(base)
      yield feature, described_class.load(base), base
    end
  end

  it 'rejects a base path with no graphics' do
    Dir.mktmpdir do |tmp|
      expect { described_class.load(File.join(tmp, 'missing')) }.to raise_error(/No graphics found/)
    end
  end

  it 'loads an image-only feature without walls' do
    expect(image_only_feature.instance_variable_get(:@walls)).to be_empty
  end

  context 'when loading 100x100 fixtures' do
    it 'loads existing files and validates dimensions and colorspaces' do
      feature = described_class.load(fixtures_base)
      actual = [
        feature.class,
        feature.base_dimensions,
        feature.category_dimensions.nil? || feature.category_dimensions == [10, 10],
        feature.exclusion_dimensions.nil? || feature.exclusion_dimensions == [20, 20],
        feature.instance_variable_get(:@graphics).keys.all? { described_class::ALLOWED_GRAPHIC_LAYERS.include?(_1) },
        feature.instance_variable_get(:@categories).keys.all? { described_class::ALLOWED_CATEGORY_LAYERS.include?(_1) },
        feature.instance_variable_get(:@exclusion).keys.all? { described_class::ALLOWED_EXCLUSION_LAYERS.include?(_1) }
      ]
      expect(actual).to eq([described_class, [100, 100], true, true, true, true, true])
    end
  end

  context 'when saving and loading a round trip' do
    it 'persists only the present layer files' do
      with_feature_round_trip do |_feature, _loaded, base|
        suffixes = %w[walls.json graphic_surface.png category_difficult.png exclusion_structure.png
                      graphic_walls.png graphic_top.png exclusion_spacing.png]
        expect(suffixes.map { |suffix| File.exist?("#{base}_#{suffix}") })
          .to eq([true, true, true, true, false, false, false])
      end
    end

    it 'reloads dimensions and walls equivalently' do
      with_feature_round_trip do |feature, loaded, _base|
        actual = [loaded.base_dimensions, loaded.category_dimensions, loaded.exclusion_dimensions,
                  loaded.instance_variable_get(:@walls).map(&:to_h)]
        expect(actual).to eq([[100, 100], [10, 10], [20, 20], feature.instance_variable_get(:@walls).map(&:to_h)])
      end
    end

    it 'reloads saved layer images equivalently' do
      with_feature_round_trip do |feature, loaded, _base|
        actual = [loaded.instance_variable_get(:@graphics)[:surface],
                  loaded.instance_variable_get(:@categories)[:difficult],
                  loaded.instance_variable_get(:@exclusion)[:structure]]
        expected = [feature.instance_variable_get(:@graphics)[:surface],
                    feature.instance_variable_get(:@categories)[:difficult],
                    feature.instance_variable_get(:@exclusion)[:structure]].map { |image| be_image_like(image) }
        expect(actual).to match(expected)
      end
    end
  end
end
