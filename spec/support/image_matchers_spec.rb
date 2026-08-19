# frozen_string_literal: true

RSpec.describe "be_image_like matcher" do
  let(:quantum) { Magick::QuantumRange }

  def rgba_image(width: 2, height: 2, color: "black", alpha: Magick::QuantumRange)
    image = Magick::Image.new(width, height) { |canvas| canvas.background_color = color }
    image.alpha(Magick::ActivateAlphaChannel)
    image.import_pixels(0, 0, width, height, "A", Array.new(width * height, alpha))
    image
  end

  it "accepts paths, Magick images, and Graphics with equivalent decoded pixels" do
    Dir.mktmpdir do |directory|
      path = File.join(directory, "encoded.png")
      image = rgba_image(color: "#336699")
      image.write(path) { |settings| settings.compression = Magick::ZipCompression }
      expect(path).to be_image_like(image)
      expect(FoundryMap::Graphic.new(image)).to be_image_like(path)
    end
  end

  it "allows a controlled per-channel difference below the configured threshold" do
    expected = rgba_image(width: 10, height: 10)
    actual = expected.copy
    actual.pixel_color(0, 0, "red")
    expect(actual).to be_image_like(expected).with_threshold(0.11)
  end

  it "requires total and every individual channel RMSE to pass" do
    expected = rgba_image(width: 2, height: 2, alpha: quantum)
    actual = expected.copy
    actual.import_pixels(0, 0, 1, 1, "A", [0])
    matcher = be_image_like(expected).with_threshold(0.3)
    expect(matcher.matches?(actual)).to be(false)
    expect(matcher.failure_message).to include("total=0.25", "alpha=0.5")
  end

  it "rejects RGB inversion, alpha inversion, and dimension changes" do
    expect(make_image(color: "white")).not_to be_image_like(make_image(color: "black"))
    expect(rgba_image(alpha: 0)).not_to be_image_like(rgba_image(alpha: quantum))
    matcher = be_image_like(make_image(width: 1, height: 1))
    expect(matcher.matches?(make_image(width: 2, height: 1))).to be(false)
    expect(matcher.failure_message).to include("image sizes differ")
  end

  it "treats missing alpha as opaque without activating the source" do
    rgb = make_image(width: 2, height: 2, color: "red")
    opaque = rgba_image(width: 2, height: 2, color: "red", alpha: quantum)
    transparent = rgba_image(width: 2, height: 2, color: "red", alpha: 0)
    original_has_alpha = rgb.alpha?

    expect(rgb).to be_image_like(opaque)
    expect(rgb).not_to be_image_like(transparent)
    expect(rgb.alpha?).to eq(original_has_alpha)
  end

  it "does not mutate colorspace or pixels of either input" do
    expected = greyscale_image([[0, quantum]])
    actual = expected.copy
    expected_snapshot = [expected.colorspace, expected.export_pixels(0, 0, 2, 1, "I")]
    actual_snapshot = [actual.colorspace, actual.export_pixels(0, 0, 2, 1, "I")]
    expect(actual).to be_image_like(expected)
    expect([expected.colorspace, expected.export_pixels(0, 0, 2, 1, "I")]).to eq(expected_snapshot)
    expect([actual.colorspace, actual.export_pixels(0, 0, 2, 1, "I")]).to eq(actual_snapshot)
  end

  it "writes an optional diagnostic difference without changing failure" do
    Dir.mktmpdir do |directory|
      path = File.join(directory, "difference.png")
      matcher = be_image_like(make_image(color: "white")).write_diff_to(path)
      expect(matcher.matches?(make_image(color: "black"))).to be(false)
      expect(File).to exist(path)
      expect(matcher.failure_message).to include("diff written")
    end
  end

  it "still reports comparison failure when diagnostic writing fails" do
    matcher = be_image_like(make_image(color: "white")).write_diff_to("/not/a/real/directory/difference.png")
    expect(matcher.matches?(make_image(color: "black"))).to be(false)
    expect(matcher.failure_message).to include("failed to write diff")
  end

  it "supports negative expectations and a useful description" do
    matcher = be_image_like(make_image(color: "black"))
    expect(matcher.matches?(make_image(color: "black"))).to be(true)
    expect(matcher.failure_message_when_negated).to include("not to be similar")
    expect(matcher.description).to include("RGBA RMSE")
  end

  it "rejects unsupported image values and invalid thresholds" do
    expect { be_image_like(make_image).matches?(Object.new) }.to raise_error(ArgumentError, /Unsupported/)
    [-0.1, 1.1, Float::NAN, Float::INFINITY, Complex(1, 0), "0.1"].each do |threshold|
      expect { be_image_like(make_image).with_threshold(threshold).matches?(make_image) }
        .to raise_error(ArgumentError, /threshold/)
    end
  end
end
