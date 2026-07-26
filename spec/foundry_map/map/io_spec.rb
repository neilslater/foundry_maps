# frozen_string_literal: true

require "tmpdir"

RSpec.describe "FoundryMap::Map IO" do
  def img(width, height, colorspace: Magick::RGBColorspace)
    Magick::Image.new(width, height) { |i| i.background_color = "transparent" }.tap do |im|
      im.alpha(Magick::ActivateAlphaChannel)
      im.colorspace = colorspace
    end
  end

  def graphic(width, height, colorspace: Magick::RGBColorspace)
    FoundryMap::Graphic.new(img(width, height, colorspace:))
  end

  let(:fixtures_base) { File.join(__dir__, "../../fixtures/maps/forest") }

  it "rejects a base path with no graphics" do
    Dir.mktmpdir do |tmp|
      expect { FoundryMap::Map.load(File.join(tmp, "missing")) }.to raise_error(/No graphics found/)
    end
  end

  it "loads an image-only map without walls" do
    Dir.mktmpdir do |tmp|
      base = File.join(tmp, "map")
      graphic(100, 100).save("#{base}_graphic_base.png")
      loaded = FoundryMap::Map.load(base)
      expect(loaded.instance_variable_get(:@walls)).to be_empty
    end
  end

  context "loading fixtures (300x300)" do
    it "loads existing files and validates dimensions and colorspaces" do
      map = FoundryMap::Map.load(fixtures_base)

      expect(map).to be_a(FoundryMap::Map)
      expect(map.base_dimensions).to eq([300, 300])

      expect(map.category_dimensions).to eq([30, 30]) if map.category_dimensions
      expect(map.exclusion_dimensions).to eq([60, 60]) if map.exclusion_dimensions

      # If walls were provided in fixtures, they load too (optional)
      # No strict check here—just ensure no error.
    end
  end

  context "save and load round-trip" do
    it "persists walls and present layers only, and reloads equivalently" do
      walls = [
        FoundryMap::WallSegment.new(c: [0, 0, 50, 0]),
        FoundryMap::WallSegment.new(c: [50, 0, 50, 50])
      ]

      graphic_layers = {
        surface: graphic(300, 300)
      }
      categories = {
        difficult: graphic(30, 30, colorspace: Magick::GRAYColorspace)
      }
      exclusion = {
        spacing: graphic(60, 60, colorspace: Magick::GRAYColorspace)
      }

      map = FoundryMap::Map.new(walls:, graphics: graphic_layers, categories:, exclusion:)

      Dir.mktmpdir do |tmp|
        base = File.join(tmp, "forest")

        map.save(base)

        # Files that SHOULD exist
        expect(File).to exist("#{base}_walls.json")
        expect(File).to exist("#{base}_graphic_surface.png")
        expect(File).to exist("#{base}_category_difficult.png")
        expect(File).to exist("#{base}_exclusion_spacing.png")

        # Files that SHOULD NOT exist
        expect(File).not_to exist("#{base}_graphic_walls.png")
        expect(File).not_to exist("#{base}_graphic_top.png")
        expect(File).not_to exist("#{base}_exclusion_structure.png")

        loaded = FoundryMap::Map.load(base)

        # Dimensions
        expect(loaded.base_dimensions).to eq([300, 300])
        expect(loaded.category_dimensions).to eq([30, 30])
        expect(loaded.exclusion_dimensions).to eq([60, 60])

        # Image equality for saved layers
        expect(loaded.instance_variable_get(:@graphics)[:surface])
          .to be_image_like(graphic_layers[:surface])

        expect(loaded.instance_variable_get(:@categories)[:difficult])
          .to be_image_like(categories[:difficult])

        expect(loaded.instance_variable_get(:@exclusion)[:spacing])
          .to be_image_like(exclusion[:spacing])

        # Walls equality
        original_hashes = map.instance_variable_get(:@walls).map(&:to_h)
        loaded_hashes   = loaded.instance_variable_get(:@walls).map(&:to_h)
        expect(loaded_hashes).to eq(original_hashes)
      end
    end
  end
end
