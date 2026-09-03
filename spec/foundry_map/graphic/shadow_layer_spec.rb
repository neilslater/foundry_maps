# frozen_string_literal: true

RSpec.describe FoundryMap::Graphic, '#shadow_layer' do
  subject(:source) { described_class.new(source_image) }

  let(:quantum) { Magick::QuantumRange }
  let(:source_image) { alpha_shape }

  def alpha_shape(width: 9, height: 9)
    image = Magick::Image.new(width, height) { |canvas| canvas.background_color = 'transparent' }
    image.alpha(Magick::ActivateAlphaChannel)
    image.pixel_color(width / 2, height / 2, 'red')
    image
  end

  def shadow(**options)
    source.shadow_layer(color: '#123456', opacity: 100, spread: 0, blur: 0, **options)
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
    graphic.image.export_pixels(0, 0, graphic.image.columns, graphic.image.rows, 'A').count do |alpha|
      alpha >= quantum / 2
    end
  end

  def greyscale_mask
    Magick::Image.new(9, 9) { |canvas| canvas.background_color = 'black' }.tap do |mask|
      mask.colorspace = Magick::GRAYColorspace
    end
  end

  def image_state(mask)
    [
      source.image.export_pixels(0, 0, 9, 9, 'RGBA'),
      mask.export_pixels(0, 0, 9, 9, 'I')
    ]
  end

  it 'retains the source dimensions' do
    expect(shadow.image).to have_attributes(columns: 9, rows: 9)
  end

  it 'colours the occupied source silhouette' do
    expected_color = Magick::Pixel.from_color('#123456')

    expect(rgba_at(shadow, 4, 4)).to eq(
      [expected_color.red, expected_color.green, expected_color.blue, quantum]
    )
  end

  it 'leaves pixels outside the source silhouette transparent' do
    expect(alpha_at(shadow, 0, 0)).to eq(0)
  end

  it 'preserves intermediate source alpha' do
    source.image.pixel_color(4, 4, Magick::Pixel.new(quantum, 0, 0, quantum / 2))

    expect(alpha_at(shadow, 4, 4)).to be_within(1).of(quantum / 2)
  end

  it 'uses a supplied greyscale mask instead of source alpha' do
    mask = greyscale_mask
    mask.pixel_color(2, 3, Magick::Pixel.new(quantum / 2, quantum / 2, quantum / 2))
    result = shadow(mask:)

    masked_alpha = [alpha_at(result, 4, 4), alpha_at(result, 2, 3)]

    expect(masked_alpha).to match([0, be_within(1).of(quantum / 2)])
  end

  it 'applies percentage opacity once' do
    alphas = [alpha_at(shadow(opacity: 50), 4, 4), alpha_at(shadow(opacity: 0), 4, 4)]

    expect(alphas).to match([be_within(1).of(quantum / 2), 0])
  end

  it 'accepts an RMagick Pixel as the colour' do
    pixel = Magick::Pixel.from_color('#654321')

    expect(rgba_at(shadow(color: pixel), 4, 4)).to eq([pixel.red, pixel.green, pixel.blue, quantum])
  end

  it 'preserves alpha supplied as part of an RMagick colour' do
    transparent_result = shadow(color: 'rgba(18, 52, 86, 0.5)')

    expect(alpha_at(transparent_result, 4, 4)).to be_within(1).of(quantum / 2)
  end

  it 'expands the occupied silhouette when spread increases' do
    hard_count = occupied_pixel_count(shadow(spread: 0))
    spread = shadow(spread: 2)

    expect([occupied_pixel_count(spread), alpha_at(spread, 4, 4)]).to match(
      [be > hard_count, be > quantum / 2]
    )
  end

  context 'with blur' do
    let(:result) { shadow(blur: 1.5) }

    it 'creates partially transparent pixels beside the silhouette' do
      expect(alpha_at(result, 3, 4)).to be_between(0, quantum).exclusive
    end

    it 'remains symmetric without translating the silhouette' do
      opposite_alphas = [alpha_at(result, 5, 4), alpha_at(result, 4, 5)]

      expect([alpha_at(result, 3, 4), alpha_at(result, 4, 3)]).to match(
        opposite_alphas.map { |alpha| be_within(1).of(alpha) }
      )
    end
  end

  context 'when the silhouette touches the canvas edge' do
    let(:source_image) do
      alpha_shape(width: 5, height: 5).tap do |image|
        image.pixel_color(2, 2, 'transparent')
        image.pixel_color(0, 0, 'red')
      end
    end
    let(:result) { shadow(spread: 2, blur: 2) }

    it 'retains the source dimensions' do
      expect(result.image).to have_attributes(columns: 5, rows: 5)
    end

    it 'clips the shadow at the edge' do
      expect(alpha_at(result, 0, 0)).to be > alpha_at(result, 4, 4)
    end
  end

  context 'when given a mask' do
    let(:mask) do
      greyscale_mask.tap do |image|
        image.alpha(Magick::ActivateAlphaChannel)
        image.pixel_color(4, 4, 'white')
      end
    end

    it 'does not mutate the source or mask' do
      before_state = image_state(mask)
      shadow(mask:, spread: 2, blur: 2)

      expect(image_state(mask)).to eq(before_state)
    end
  end

  it 'reuses the legacy shadow-only fixture as a visual regression' do
    object = test_graphic('drop_shadow/b_object.png')
    layer = object.shadow_layer(color: 'cyan', opacity: 75, spread: 3, blur: 5)
    result = test_graphic('drop_shadow/background.jpg').composite(graphic: layer)

    expect(result).to be_image_like(test_graphic('drop_shadow/expect_blue10_so.png'))
  end

  {
    opacity: [-1, 101, Float::NAN],
    spread: [-1],
    blur: [Float::INFINITY, '1']
  }.each do |option, values|
    values.each do |value|
      it "rejects #{value.inspect} as #{option}" do
        expect { shadow(**{ option => value }) }.to raise_error(ArgumentError, /#{option}/)
      end
    end
  end

  it 'rejects a missing alpha channel when no mask is supplied' do
    opaque = described_class.new(make_image(color: 'red'))

    expect do
      opaque.shadow_layer(color: 'black', opacity: 100, spread: 0, blur: 0)
    end.to raise_error(ArgumentError, /active alpha/)
  end

  it 'rejects an empty mask image list' do
    expect { shadow(mask: Magick::ImageList.new) }.to raise_error(ArgumentError, /contain an image/)
  end

  it 'rejects a mask with different dimensions' do
    too_small = greyscale_mask.crop(0, 0, 2, 2)

    expect { shadow(mask: too_small) }.to raise_error(ArgumentError, /dimensions/)
  end

  it 'rejects a mask outside the greyscale colourspace' do
    rgb_mask = make_image(width: 9, height: 9, color: 'white')

    expect { shadow(mask: rgb_mask) }.to raise_error(ArgumentError, /GRAYColorspace/)
  end

  it 'translates RMagick colour rejection into ArgumentError' do
    expect { shadow(color: Object.new) }.to raise_error(ArgumentError, /color is not accepted by RMagick/)
  end
end
