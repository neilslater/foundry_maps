# frozen_string_literal: true

RSpec.describe FoundryMap::Graphic, '#composite' do
  def composite_case(options)
    background.composite(
      graphic: public_send(options.fetch(:overlay, :rgba_trans)),
      offset: options.fetch(:offset, FoundryMap::Vector.zero),
      compose: options.fetch(:compose, 'Over'),
      opacity: options.fetch(:opacity, 100),
      mask: composite_mask(options)
    )
  end

  def composite_mask(options)
    mask_name = options.fetch(:mask, :mask_gs_png)
    return unless mask_name

    { graphic: public_send(mask_name) }.merge(options.fetch(:mask_options, {}))
  end

  def image_match_threshold = 0.01
  def mask_alpha = test_graphic("#{folder}/g_mask_alpha.png")
  def mask_gs_png = test_graphic("#{folder}/f_mask_gs.png")
  def mask_gs_jpg = test_graphic("#{folder}/e_mask_gs.jpg")
  def rgba_trans = test_graphic("#{folder}/b_source_rgba_trans.png")
  def rgba_opaque = test_graphic("#{folder}/a_source_rgba_opaque.png")
  def background = test_graphic("#{folder}/background.png")
  def folder = 'composite'

  describe 'alpha-composite compatibility' do
    subject(:compatibility_required) do
      background.send(:legacy_alpha_composite?, source.image, operator)
    end

    let(:background) { test_graphic('composite/background.png') }
    let(:source) { test_graphic('composite/g_mask_alpha.png') }
    let(:operator) { Magick::ScreenCompositeOp }

    context 'with Difference' do
      let(:operator) { Magick::DifferenceCompositeOp }

      it 'uses compatibility compositing without probing Screen' do
        allow(FoundryMap::Graphic::Composite).to receive(:native_alpha_screen_composite?).and_raise('Screen probe')
        expect(compatibility_required).to be(true)
      end
    end

    it 'uses compatibility compositing for Screen when native alpha Screen is broken' do
      allow(FoundryMap::Graphic::Composite).to receive(:native_alpha_screen_composite?).and_return(false)

      expect(compatibility_required).to be(true)
    end

    it 'uses native compositing for Screen when native alpha Screen is correct' do
      allow(FoundryMap::Graphic::Composite).to receive(:native_alpha_screen_composite?).and_return(true)

      expect(compatibility_required).to be(false)
    end

    context 'with another operator' do
      let(:operator) { Magick::OverCompositeOp }

      it 'does not use compatibility compositing' do
        expect(compatibility_required).to be(false)
      end
    end

    context 'without source alpha' do
      let(:source) { test_graphic('composite/d_source_rgb.png') }

      it 'does not use compatibility compositing' do
        expect(compatibility_required).to be(false)
      end
    end
  end

  describe 'Difference alpha weighting' do
    let(:base) { described_class.new(make_image(width: 3, height: 1, color: 'rgb(25%,50%,75%)')) }
    let(:source) { make_image(width: 1, height: 1, color: 'rgba(75%,25%,50%,0.25)') }

    def normalized_rgb(graphic, column)
      rgb_at(graphic.image, column, 0).map { |value| value.to_f / Magick::QuantumRange }
    end

    it 'applies source alpha once and respects the offset' do
      result = base.composite(graphic: source, compose: 'Difference', offset: [1, 0])

      pixels = 3.times.map { |column| normalized_rgb(result, column) }

      expect(pixels).to match([
                                normalized_rgb(base, 0),
                                [be_within(0.0001).of(0.3125), be_within(0.0001).of(0.4375),
                                 be_within(0.0001).of(0.625)],
                                normalized_rgb(base, 2)
                              ])
    end

    it 'multiplies source alpha by the requested opacity once' do
      result = base.composite(graphic: source, compose: 'Difference', opacity: 40)

      expect(normalized_rgb(result, 0)).to match([
                                                   be_within(0.0001).of(0.275), be_within(0.0001).of(0.475),
                                                   be_within(0.0001).of(0.7)
                                                 ])
    end

    it 'leaves the base unchanged for zero opacity' do
      result = base.composite(graphic: source, compose: 'Difference', opacity: 0)

      expect(result).to be_image_like(base).with_threshold(0)
    end

    it 'preserves the input pixels and alpha' do
      original = source.export_pixels(0, 0, 1, 1, 'RGBA')
      base.composite(graphic: source, compose: 'Difference')

      expect(source.export_pixels(0, 0, 1, 1, 'RGBA')).to eq(original)
    end
  end

  it 'accepts an ImageMagick compose operator' do
    background = test_graphic('composite/background.png')
    overlay = test_graphic('composite/a_source_rgba_opaque.png')
    result = background.composite(graphic: overlay, compose: Magick::OverCompositeOp)
    expect(result).to be_a(described_class)
  end

  it 'rejects an unknown compose operator' do
    background = test_graphic('composite/background.png')
    overlay = test_graphic('composite/a_source_rgba_opaque.png')
    expect do
      background.composite(graphic: overlay, compose: 'Missing')
    end.to raise_error(ArgumentError, /Unknown compose operator/)
  end

  composite_cases = [
    ['composites translucent RGBA through a greyscale PNG mask', { expected: 'basic' }],
    ['feathers a greyscale PNG mask', { expected: 'feathered', mask_options: { feather: 10 } }],
    ['negates a greyscale PNG mask', { expected: 'negate', mask_options: { negate: true } }],
    ['applies Difference through a negated PNG mask',
     { expected: 'masked_diff', compose: 'Difference', mask_options: { negate: true } }],
    ['applies Multiply through a negated PNG mask',
     { expected: 'masked_mult', compose: 'Multiply', mask_options: { negate: true } }],
    ['applies 70% opacity through a PNG mask', { expected: 'basic_op70', opacity: 70 }],
    ['combines 60% opacity, Difference, and a negated mask',
     { expected: 'masked_diff_op60', opacity: 60, compose: 'Difference', mask_options: { negate: true } }],
    ['composites through a greyscale JPEG mask', { expected: 'basic', mask: :mask_gs_jpg }],
    ['feathers a greyscale JPEG mask',
     { expected: 'feathered', mask: :mask_gs_jpg, mask_options: { feather: 10 } }],
    ['negates a greyscale JPEG mask',
     { expected: 'negate', mask: :mask_gs_jpg, mask_options: { negate: true } }],
    ['applies Difference through a negated JPEG mask',
     { expected: 'masked_diff', mask: :mask_gs_jpg, compose: 'Difference', mask_options: { negate: true } }],
    ['applies Multiply through a negated JPEG mask',
     { expected: 'masked_mult', mask: :mask_gs_jpg, compose: 'Multiply', mask_options: { negate: true } }],
    ['uses a PNG alpha channel as a mask',
     { expected: 'basic', mask: :mask_alpha, mask_options: { use_alpha: true } }],
    ['feathers a PNG alpha-channel mask',
     { expected: 'feathered', mask: :mask_alpha, mask_options: { use_alpha: true, feather: 10 } }],
    ['negates a PNG alpha-channel mask',
     { expected: 'negate', mask: :mask_alpha, mask_options: { use_alpha: true, negate: true } }],
    ['applies Difference through a negated alpha-channel mask',
     { expected: 'masked_diff', mask: :mask_alpha, compose: 'Difference',
       mask_options: { use_alpha: true, negate: true } }],
    ['applies Multiply through a negated alpha-channel mask',
     { expected: 'masked_mult', mask: :mask_alpha, compose: 'Multiply',
       mask_options: { use_alpha: true, negate: true } }],
    ['combines 50% opacity and feathering on an alpha-channel mask',
     { expected: 'feathered_op50', mask: :mask_alpha, opacity: 50,
       mask_options: { feather: 10, use_alpha: true } }],
    ['applies Multiply without a mask', { expected: 'mult', mask: nil, compose: 'Multiply' }],
    ['offsets an opaque overlay through a PNG mask',
     { expected: 'offset', overlay: :rgba_opaque, offset: FoundryMap::Vector.new(25, 50) }],
    ['offsets an opaque overlay through a JPEG mask',
     { expected: 'offset', overlay: :rgba_opaque, mask: :mask_gs_jpg, offset: FoundryMap::Vector.new(25, 50) }],
    ['offsets an opaque overlay through an alpha-channel mask',
     { expected: 'offset', overlay: :rgba_opaque, mask: :mask_alpha, offset: FoundryMap::Vector.new(25, 50),
       mask_options: { use_alpha: true } }],
    ['mixes an opaque overlay at 50% without a mask',
     { expected: 'mix_op50', overlay: :rgba_opaque, mask: nil, opacity: 50 }],
    ['self-masks a greyscale overlay',
     { expected: 'self_mask', overlay: :mask_gs_png, mask: :mask_gs_png }],
    ['screens a self-masked greyscale overlay',
     { expected: 'mask_screen', overlay: :mask_gs_png, mask: :mask_gs_png, compose: 'Screen' }],
    ['screens a greyscale overlay without a mask',
     { expected: 'screen', overlay: :mask_gs_png, mask: nil, compose: 'Screen' }],
    ['composites an alpha PNG without a mask', { expected: 'alpha', overlay: :mask_alpha, mask: nil }],
    ['screens an alpha PNG at 30% without a mask',
     { expected: 'screen_op30', overlay: :mask_alpha, mask: nil, compose: 'Screen', opacity: 30 }],
    ['screens an alpha PNG without a mask',
     { expected: 'screen', overlay: :mask_alpha, mask: nil, compose: 'Screen' }]
  ]

  composite_cases.each do |description, options|
    it description do
      expected = test_graphic("#{folder}/expect_#{options.fetch(:expected)}.png")
      expect(composite_case(options)).to be_image_like(expected).with_threshold(image_match_threshold)
    end
  end
end
