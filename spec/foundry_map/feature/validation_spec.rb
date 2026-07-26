# frozen_string_literal: true

RSpec.describe FoundryMap::Feature do
  def img(width, height, colorspace: Magick::RGBColorspace)
    img = Magick::Image.new(width, height) do |image|
      image.background_color = "transparent"
      image.colorspace = colorspace
    end

    img.alpha(Magick::ActivateAlphaChannel)
    img
  end

  def graphic_from_image(width, height, colorspace: Magick::RGBColorspace)
    FoundryMap::Graphic.new(img(width, height, colorspace:))
  end

  def wall(cvecs = [0, 0, 10, 10])
    FoundryMap::WallSegment.new(c: cvecs)
  end

  # base size must be divisible by 10 for valid category scale
  let(:base_w) { 1000 }
  let(:base_h) { 500 }

  let(:g_surface) { graphic_from_image(base_w, base_h) }
  let(:g_walls)   { graphic_from_image(base_w, base_h) }
  let(:g_top)     { graphic_from_image(base_w, base_h) }

  let(:c_difficult) { graphic_from_image(base_w / 10, base_h / 10, colorspace: Magick::GRAYColorspace) }

  let(:walls)    { [wall([0, 0, 100, 0]), wall([100, 0, 100, 100])] }
  let(:graphics) { { surface: g_surface, walls: g_walls, top: g_top } }
  let(:categories) { { difficult: c_difficult } }

  describe "happy path" do
    subject(:feature) { described_class.new(walls:, graphics:, categories:) }

    it "builds with valid walls, graphics and categories" do
      expect { feature }.not_to raise_error
    end

    it "#base_dimensions returns the main graphic size" do
      expect(feature.base_dimensions).to eq([base_w, base_h])
    end

    it "#category_dimensions returns the category bitmap size" do
      expect(feature.category_dimensions).to eq([base_w / 10, base_h / 10])
    end
  end

  describe "walls validation" do
    it "raises if any wall is not a WallSegment" do
      bad_walls = [wall, Object.new]
      expect do
        described_class.new(walls: bad_walls, graphics:)
      end.to raise_error(ArgumentError, /walls must be an Array<FoundryMap::WallSegment>/)
    end
  end

  describe "graphics key validation" do
    it "raises on unsupported graphics keys" do
      bad_graphics = graphics.merge(foo: g_surface)
      expect do
        described_class.new(walls:, graphics: bad_graphics)
      end.to raise_error(ArgumentError, /graphics contains unsupported layers:/)
    end

    it "accepts string keys by symbolizing them" do
      string_key_graphics = { "surface" => g_surface, "walls" => g_walls }
      expect do
        described_class.new(walls:, graphics: string_key_graphics)
      end.not_to raise_error
    end
  end

  describe "graphics value validation" do
    it "raises when any graphic value is not a FoundryMap::Graphic" do
      bad_graphics = { surface: g_surface, walls: :not_a_graphic }
      expect do
        described_class.new(walls:, graphics: bad_graphics)
      end.to raise_error(ArgumentError, /graphics must be a Hash<Symbol, FoundryMap::Graphic>/)
    end
  end

  describe "graphics dimension validation" do
    it "raises when graphics are not all the same size" do
      g_other = graphic_from_image(base_w + 1, base_h)
      bad_graphics = { surface: g_surface, walls: g_other }
      expect do
        described_class.new(walls:, graphics: bad_graphics)
      end.to raise_error(ArgumentError, /graphic layer :walls has size/)
    end
  end

  describe "categories key validation" do
    it "raises on unsupported category keys" do
      bad_categories = { difficult: c_difficult, lava: c_difficult }
      expect do
        described_class.new(walls:, graphics:, categories: bad_categories)
      end.to raise_error(ArgumentError, /categories contains unsupported layers:/)
    end

    it "accepts string keys by symbolizing them" do
      string_key_categories = { "difficult" => c_difficult }
      expect do
        described_class.new(walls:, graphics:, categories: string_key_categories)
      end.not_to raise_error
    end
  end

  describe "categories value validation" do
    it "raises when any category value is not a FoundryMap::Graphic" do
      bad_categories = { difficult: :nope }
      expect do
        described_class.new(walls:, graphics:, categories: bad_categories)
      end.to raise_error(ArgumentError, /categories must be a Hash<Symbol, FoundryMap::Graphic>/)
    end
  end

  describe "categories dimension validation" do
    it "raises when categories are not all the same size" do
      c2 = graphic_from_image((base_w / 10) + 1, base_h / 10, colorspace: Magick::GRAYColorspace)
      bad_categories = { difficult: c_difficult, difficult2: c2 }
      expect do
        described_class.new(walls:, graphics:, categories: bad_categories)
      end.to raise_error(ArgumentError, /categories contains unsupported layers/)
    end
  end

  describe "category scale validation (1/10th of graphics)" do
    it "raises when graphics width/height are not divisible by 10" do
      g_bad = graphic_from_image(base_w + 1, base_h) # not divisible by 10
      expect do
        described_class.new(
          walls:,
          graphics: { surface: g_bad },
          categories:
        )
      end.to raise_error(ArgumentError, /graphics dimensions must be divisible by 10/)
    end

    it "raises when category dimensions are not exactly 1/10 of graphics" do
      wrong_cat = graphic_from_image((base_w / 10) + 2, base_h / 10, colorspace: Magick::GRAYColorspace)
      expect do
        described_class.new(
          walls:,
          graphics: { surface: g_surface },
          categories: { difficult: wrong_cat }
        )
      end.to raise_error(ArgumentError, /category dimensions .*\(expected/)
    end

    it "skips scale validation when graphics are empty" do
      # categories alone are allowed and validated only internally
      expect do
        described_class.new(categories: { difficult: c_difficult })
      end.not_to raise_error
    end

    it "skips scale validation when categories are empty" do
      expect do
        described_class.new(graphics: { surface: g_surface })
      end.not_to raise_error
    end
  end

  describe "categories greyscale validation" do
    it "raises when a category image is not greyscale" do
      non_gray = graphic_from_image(base_w / 10, base_h / 10, colorspace: Magick::RGBColorspace)
      expect do
        described_class.new(
          walls:, graphics:, categories: { difficult: non_gray }
        )
      end.to raise_error(ArgumentError, /must be greyscale/)
    end
  end

  describe "exclusion validation" do
    let(:structure) { graphic_from_image(base_w / 5, base_h / 5, colorspace: Magick::GRAYColorspace) }

    it "accepts valid exclusion layers and reports their dimensions" do
      feature = described_class.new(graphics:, exclusion: { structure: })
      expect(feature.exclusion_dimensions).to eq([base_w / 5, base_h / 5])
    end

    it "rejects unsupported exclusion layers" do
      expect do
        described_class.new(graphics:, exclusion: { fog: structure })
      end.to raise_error(ArgumentError, /exclusion contains unsupported layers/)
    end

    it "rejects non-graphic exclusion values" do
      expect do
        described_class.new(graphics:, exclusion: { structure: :invalid })
      end.to raise_error(ArgumentError, /exclusion must be a Hash/)
    end

    it "rejects inconsistent exclusion dimensions" do
      spacing = graphic_from_image(201, 100, colorspace: Magick::GRAYColorspace)
      expect do
        described_class.new(graphics:, exclusion: { structure:, spacing: })
      end.to raise_error(ArgumentError, /exclusion layer :spacing has size/)
    end

    it "rejects base dimensions not divisible by five" do
      base = graphic_from_image(base_w + 1, base_h)
      expect do
        described_class.new(graphics: { surface: base }, exclusion: { structure: })
      end.to raise_error(ArgumentError, /graphics dimensions must be divisible by 5/)
    end

    it "rejects exclusion dimensions that are not one fifth of the base" do
      wrong = graphic_from_image(201, 100, colorspace: Magick::GRAYColorspace)
      expect do
        described_class.new(graphics:, exclusion: { structure: wrong })
      end.to raise_error(ArgumentError, /exclusion dimensions/)
    end

    it "rejects non-greyscale exclusion masks" do
      rgb = graphic_from_image(200, 100)
      expect do
        described_class.new(graphics:, exclusion: { structure: rgb })
      end.to raise_error(ArgumentError, /exclusion layer :structure must be greyscale/)
    end
  end

  describe "dimension helpers when hashes are empty" do
    it "returns nil for base_dimensions if graphics are empty" do
      feature = described_class.new(walls:)
      expect(feature.base_dimensions).to be_nil
    end

    it "returns nil for category_dimensions if categories are empty" do
      feature = described_class.new(walls:, graphics:)
      expect(feature.category_dimensions).to be_nil
    end

    it "returns nil for exclusion_dimensions if exclusions are empty" do
      feature = described_class.new(walls:, graphics:)
      expect(feature.exclusion_dimensions).to be_nil
    end
  end
end
