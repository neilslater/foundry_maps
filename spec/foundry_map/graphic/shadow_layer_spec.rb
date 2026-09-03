# frozen_string_literal: true

RSpec.describe "FoundryMap::Graphic#shadow_layer" do
  subject(:source) { FoundryMap::Graphic.new(source_image) }

  let(:quantum) { Magick::QuantumRange }
  let(:source_image) { alpha_shape }

  def alpha_shape(width: 9, height: 9)
    image = Magick::Image.new(width, height) { |canvas| canvas.background_color = "transparent" }
    image.alpha(Magick::ActivateAlphaChannel)
    image.pixel_color(width / 2, height / 2, "red")
    image
  end

  def shadow(**options)
    source.shadow_layer(color: "#123456", opacity: 100, spread: 0, blur: 0, **options)
  end

  def rgba_at(graphic, horizontal_coordinate, vertical_coordinate)
    graphic.image.pixel_color(horizontal_coordinate, vertical_coordinate).then do |pixel|
      [pixel.red, pixel.green, pixel.blue, pixel.alpha]
    end
  end

  def alpha_at(graphic, horizontal_coordinate, vertical_coordinate)
    graphic.image.pixel_color(horizontal_coordinate, vertical_coordinate).alpha
  end

  def occupied_pixel_count(graphic)
    graphic.image.export_pixels(0, 0, graphic.image.columns, graphic.image.rows, "A").count do |alpha|
      alpha >= quantum / 2
    end
  end

  it "returns only a coloured hard silhouette with the source dimensions" do
    result = shadow
    expected_color = Magick::Pixel.from_color("#123456")

    expect([result.image.columns, result.image.rows]).to eq([9, 9])
    expect(rgba_at(result, 4, 4)).to eq(
      [expected_color.red, expected_color.green, expected_color.blue, quantum]
    )
    expect(alpha_at(result, 0, 0)).to eq(0)
  end

  it "preserves intermediate source alpha" do
    source.image.pixel_color(4, 4, Magick::Pixel.new(quantum, 0, 0, quantum / 2))

    expect(alpha_at(shadow, 4, 4)).to be_within(1).of(quantum / 2)
  end

  it "uses a supplied greyscale mask instead of source alpha" do
    mask = Magick::Image.new(9, 9) { |canvas| canvas.background_color = "black" }
    mask.colorspace = Magick::GRAYColorspace
    mask.pixel_color(2, 3, Magick::Pixel.new(quantum / 2, quantum / 2, quantum / 2))

    result = shadow(mask:)

    expect(alpha_at(result, 4, 4)).to eq(0)
    expect(alpha_at(result, 2, 3)).to be_within(1).of(quantum / 2)
  end

  it "applies percentage opacity once" do
    expect(alpha_at(shadow(opacity: 50), 4, 4)).to be_within(1).of(quantum / 2)
    expect(alpha_at(shadow(opacity: 0), 4, 4)).to eq(0)
  end

  it "accepts an RMagick Pixel as the colour" do
    pixel = Magick::Pixel.from_color("#654321")

    expect(rgba_at(shadow(color: pixel), 4, 4)).to eq([pixel.red, pixel.green, pixel.blue, quantum])
  end

  it "preserves alpha supplied as part of an RMagick colour" do
    result = shadow(color: "rgba(18, 52, 86, 0.5)")

    expect(alpha_at(result, 4, 4)).to be_within(1).of(quantum / 2)
  end

  it "expands the occupied silhouette when spread increases" do
    hard = shadow(spread: 0)
    spread = shadow(spread: 2)

    expect(occupied_pixel_count(spread)).to be > occupied_pixel_count(hard)
    expect(alpha_at(spread, 4, 4)).to be > quantum / 2
  end

  it "blurs symmetrically without translating the silhouette" do
    result = shadow(blur: 1.5)

    expect(alpha_at(result, 3, 4)).to be_between(0, quantum).exclusive
    expect(alpha_at(result, 3, 4)).to be_within(1).of(alpha_at(result, 5, 4))
    expect(alpha_at(result, 4, 3)).to be_within(1).of(alpha_at(result, 4, 5))
  end

  it "retains fixed-canvas clipping" do
    edge_source = FoundryMap::Graphic.new(alpha_shape(width: 5, height: 5))
    edge_source.image.pixel_color(2, 2, "transparent")
    edge_source.image.pixel_color(0, 0, "red")

    result = edge_source.shadow_layer(color: "black", opacity: 100, spread: 2, blur: 2)

    expect([result.image.columns, result.image.rows]).to eq([5, 5])
    expect(alpha_at(result, 0, 0)).to be > alpha_at(result, 4, 4)
  end

  it "does not mutate the source or supplied mask" do
    mask = Magick::Image.new(9, 9) { |canvas| canvas.background_color = "black" }
    mask.colorspace = Magick::GRAYColorspace
    mask.alpha(Magick::ActivateAlphaChannel)
    mask.pixel_color(4, 4, "white")
    source_before = source.image.export_pixels(0, 0, 9, 9, "RGBA")
    mask_before = mask.export_pixels(0, 0, 9, 9, "I")

    shadow(mask:, spread: 2, blur: 2)

    expect(source.image.export_pixels(0, 0, 9, 9, "RGBA")).to eq(source_before)
    expect(mask.export_pixels(0, 0, 9, 9, "I")).to eq(mask_before)
  end

  it "reuses the legacy shadow-only fixture as a visual regression" do
    object = test_graphic("drop_shadow/b_object.png")
    background = test_graphic("drop_shadow/background.jpg")
    expected = test_graphic("drop_shadow/expect_blue10_so.png")

    layer = object.shadow_layer(color: "cyan", opacity: 75, spread: 3, blur: 5)
    result = background.composite(graphic: layer)

    expect(result).to be_image_like(expected)
  end

  it "rejects invalid opacity and distance values" do
    expect { shadow(opacity: -1) }.to raise_error(ArgumentError, /opacity/)
    expect { shadow(opacity: 101) }.to raise_error(ArgumentError, /opacity/)
    expect { shadow(opacity: Float::NAN) }.to raise_error(ArgumentError, /opacity/)
    expect { shadow(spread: -1) }.to raise_error(ArgumentError, /spread/)
    expect { shadow(blur: Float::INFINITY) }.to raise_error(ArgumentError, /blur/)
    expect { shadow(blur: "1") }.to raise_error(ArgumentError, /blur/)
  end

  it "rejects a missing alpha channel when no mask is supplied" do
    opaque = FoundryMap::Graphic.new(make_image(color: "red"))

    expect do
      opaque.shadow_layer(color: "black", opacity: 100, spread: 0, blur: 0)
    end.to raise_error(ArgumentError, /active alpha/)
  end

  it "rejects invalid mask dimensions and colourspace" do
    too_small = Magick::Image.new(2, 2) { |canvas| canvas.background_color = "black" }
    too_small.colorspace = Magick::GRAYColorspace
    rgb_mask = make_image(width: 9, height: 9, color: "white")

    expect { shadow(mask: Magick::ImageList.new) }.to raise_error(ArgumentError, /contain an image/)
    expect { shadow(mask: too_small) }.to raise_error(ArgumentError, /dimensions/)
    expect { shadow(mask: rgb_mask) }.to raise_error(ArgumentError, /GRAYColorspace/)
  end

  it "translates RMagick colour rejection into ArgumentError" do
    expect { shadow(color: Object.new) }.to raise_error(ArgumentError, /color is not accepted by RMagick/)
  end
end
