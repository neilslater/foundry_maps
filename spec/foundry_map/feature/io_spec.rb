# frozen_string_literal: true

require "tmpdir"

RSpec.describe "FoundryMap::Feature IO" do
  def img(width, height, colorspace: Magick::RGBColorspace)
    Magick::Image.new(width, height) { |i| i.background_color = "transparent" }.tap do |im|
      im.alpha(Magick::ActivateAlphaChannel)
      im.colorspace = colorspace
    end
  end

  def graphic(width, height, colorspace: Magick::RGBColorspace)
    FoundryMap::Graphic.new(img(width, height, colorspace:))
  end

  let(:fixtures_base) { File.join(__dir__, "../../fixtures/features/tree") }

  it "rejects a base path with no graphics" do
    Dir.mktmpdir do |tmp|
      expect { FoundryMap::Feature.load(File.join(tmp, "missing")) }.to raise_error(/No graphics found/)
    end
  end

  it "loads an image-only feature without walls" do
    Dir.mktmpdir do |tmp|
      base = File.join(tmp, "feature")
      graphic(100, 100).save("#{base}_graphic_surface.png")
      loaded = FoundryMap::Feature.load(base)
      expect(loaded.instance_variable_get(:@walls)).to be_empty
    end
  end

  context "loading fixtures (100x100)" do
    it "loads existing files and validates dimensions and colorspaces" do
      feature = FoundryMap::Feature.load(fixtures_base)

      expect(feature).to be_a(FoundryMap::Feature)
      expect(feature.base_dimensions).to eq([100, 100])

      # If present, these are validated by the class already; assert expected sizes.
      expect(feature.category_dimensions).to eq([10, 10]) if feature.category_dimensions
      expect(feature.exclusion_dimensions).to eq([20, 20]) if feature.exclusion_dimensions

      # Keys are within allowed vocabs
      expect(feature.instance_variable_get(:@graphics).keys)
        .to all(satisfy { |k| FoundryMap::Feature::ALLOWED_GRAPHIC_LAYERS.include?(k) })
      expect(feature.instance_variable_get(:@categories).keys)
        .to all(satisfy { |k| FoundryMap::Feature::ALLOWED_CATEGORY_LAYERS.include?(k) })
      expect(feature.instance_variable_get(:@exclusion).keys)
        .to all(satisfy { |k| FoundryMap::Feature::ALLOWED_EXCLUSION_LAYERS.include?(k) })
    end
  end

  context "save and load round-trip" do
    it "persists walls and present layers only, and reloads equivalently" do
      # Build a tiny feature with select layers
      walls = [
        FoundryMap::WallSegment.new(c: [0, 0, 10, 0]),
        FoundryMap::WallSegment.new(c: [10, 0, 10, 10])
      ]

      graphics = {
        surface: graphic(100, 100) # only save one main layer
      }
      categories = {
        difficult: graphic(10, 10, colorspace: Magick::GRAYColorspace)
      }
      exclusion = {
        structure: graphic(20, 20, colorspace: Magick::GRAYColorspace)
      }

      feature = FoundryMap::Feature.new(walls:, graphics:, categories:, exclusion:)

      Dir.mktmpdir do |tmp|
        base = File.join(tmp, "tree") # no trailing underscore here

        feature.save(base)

        # Files that SHOULD exist
        expect(File).to exist("#{base}_walls.json")
        expect(File).to exist("#{base}_graphic_surface.png")
        expect(File).to exist("#{base}_category_difficult.png")
        expect(File).to exist("#{base}_exclusion_structure.png")

        # Files that SHOULD NOT exist (we didn't save them)
        expect(File).not_to exist("#{base}_graphic_walls.png")
        expect(File).not_to exist("#{base}_graphic_top.png")
        expect(File).not_to exist("#{base}_exclusion_spacing.png")

        loaded = FoundryMap::Feature.load(base)

        # Dimensions
        expect(loaded.base_dimensions).to eq([100, 100])
        expect(loaded.category_dimensions).to eq([10, 10])
        expect(loaded.exclusion_dimensions).to eq([20, 20])

        # Image equality for saved layers
        expect(loaded.instance_variable_get(:@graphics)[:surface])
          .to be_image_like(graphics[:surface])

        expect(loaded.instance_variable_get(:@categories)[:difficult])
          .to be_image_like(categories[:difficult])

        expect(loaded.instance_variable_get(:@exclusion)[:structure])
          .to be_image_like(exclusion[:structure])

        # Walls equality (IDs persisted, so hashes should match)
        original_hashes = feature.instance_variable_get(:@walls).map(&:to_h)
        loaded_hashes   = loaded.instance_variable_get(:@walls).map(&:to_h)
        expect(loaded_hashes).to eq(original_hashes)
      end
    end
  end
end
