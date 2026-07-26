# frozen_string_literal: true

RSpec.describe FoundryMap::Graphic do
  describe "initialization & coercion" do
    it "coerces from a String file path" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "img.png")
        make_image(color: "red").write(path)

        graphic = described_class.new(path)
        expect(graphic.image).to be_a(Magick::Image)
        expect([graphic.image.columns, graphic.image.rows]).to eq([4, 3])
        expect(rgb_at(graphic.image, 0, 0)).to(satisfy { |(r, g_, b)| r > g_ && r > b }) # looks red
      end
    end

    it "coerces from a Magick::Image (clones by default)" do
      src = make_image(color: "green")
      graphic = described_class.new(src) # clone: true (default)

      # Mutate the source; Graphic should be unaffected (since it cloned)
      src.pixel_color(0, 0, "blue")
      expect(rgb_at(src, 0, 0)).to(satisfy { |(r, g_, b)| b > r && b > g_ }) # now blue
      expect(rgb_at(graphic.image, 0, 0)).to(satisfy { |(r, g_, b)| g_ > r && g_ > b }) # still green
      expect(graphic.image).not_to equal(src)
    end

    it "can keep reference when clone: false" do
      src = make_image(color: "yellow")
      graphic = described_class.new(src, clone: false)

      # Mutate the source; Graphic should reflect change (same object)
      src.pixel_color(0, 0, "black")
      expect(rgb_at(graphic.image, 0, 0)).to(satisfy { |(r, g_, b)| r.zero? && g_.zero? && b.zero? })
      expect(graphic.image).to equal(src)
    end

    it "coerces from a Magick::ImageList (takes first, cloned by default)" do
      img1 = make_image(color: "red")
      img2 = make_image(color: "blue")
      list = Magick::ImageList.new << img1 << img2

      graphic = described_class.new(list) # clone: true
      expect([graphic.image.columns, graphic.image.rows]).to eq([4, 3])
      expect(rgb_at(graphic.image, 0, 0)).to(satisfy { |(r, g_, b)| r > g_ && r > b }) # from first (red)
      expect(graphic.image).not_to equal(list.first)
    end

    it "coerces from a FoundryMap::Graphic (cloned by default)" do
      base = described_class.new(make_image(color: "purple"))
      graphic = described_class.new(base) # clone: true

      expect(graphic.image).to be_a(Magick::Image)
      expect(graphic.image).not_to equal(base.image)

      # Mutate base; graphic remains unchanged
      base.image.pixel_color(0, 0, "white")
      expect(rgb_at(graphic.image, 0, 0)).not_to eq(rgb_at(base.image, 0, 0))
    end

    it "keeps a Graphic image reference when cloning is disabled" do
      source = described_class.new(make_image)
      expect(described_class.new(source, clone: false).image).to equal(source.image)
    end

    it "keeps an ImageList image reference when cloning is disabled" do
      list = Magick::ImageList.new << make_image
      expect(described_class.new(list, clone: false).image).to equal(list.first)
    end

    it "loads a path when cloning is disabled" do
      path = File.join(__dir__, "../fixtures/composite/background.png")
      expect(described_class.new(path, clone: false).image).to be_a(Magick::Image)
    end

    it "rejects unsupported types with and without cloning" do
      expect { described_class.new(Object.new) }.to raise_error(ArgumentError, /Unsupported image type/)
      expect { described_class.new(Object.new, clone: false) }.to raise_error(ArgumentError, /Unsupported image type/)
    end

    it "wraps image read errors as argument errors" do
      expect { described_class.new("/not/a/real/image.png") }.to raise_error(ArgumentError, /Failed to read image/)
    end
  end

  describe ".load and #save" do
    it "loads from file via .load and saves via #save" do
      Dir.mktmpdir do |dir|
        src_path = File.join(dir, "src.png")
        out_path = File.join(dir, "out.png")

        make_image(color: "cyan").write(src_path)

        graphic = described_class.load(src_path)
        expect([graphic.image.columns, graphic.image.rows]).to eq([4, 3])
        expect(rgb_at(graphic.image, 0, 0)).to(satisfy { |(r, g_, b)| g_ > r && b > r }) # cyan-ish

        graphic.save(out_path)
        expect(File).to exist(out_path)

        re = Magick::Image.read(out_path).first
        expect([re.columns, re.rows]).to eq([4, 3])
      end
    end

    # This is really a double-check on the matcher be_image_like
    it "loads the expected file" do
      expected = test_graphic("composite/background.png")

      graphic = described_class.load(File.join(__dir__, "../fixtures/composite/background.png"))

      expect(graphic).to be_image_like(expected)
    end
  end

  describe "#clone" do
    it "returns a deep-copied Graphic and image" do
      g1 = described_class.new(make_image(color: "orange"))
      g2 = g1.clone

      expect(g2).to be_a(described_class)
      expect(g2).not_to equal(g1)
      expect(g2.image).to be_a(Magick::Image)
      expect(g2.image).not_to equal(g1.image)

      # Mutate clone; original must not change
      g2.image.pixel_color(0, 0, "black")
      expect(rgb_at(g1.image, 0, 0)).not_to(satisfy { |(r, g_, b)| r.zero? && g_.zero? && b.zero? })
    end
  end
end
