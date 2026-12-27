# frozen_string_literal: true

RSpec.describe FoundryMap::Graphic, '#rotate' do
  %w[a].product([0, 30, 60, 90]).each do |input_image, angle|
    it "rotates input_#{input_image}.png by #{angle} degrees" do
      base = test_graphic("rotate/input_#{input_image}.png")
      expected = test_graphic("rotate/output_#{input_image}_#{angle}.png")
      expect(base.rotate(angle)).to be_image_like(expected).with_threshold(0.03)
    end
  end

  it 'preserves all colours and opacity when turning an RGB PNG by 90 degrees' do
    source = test_graphic('apply_mask/d_source_rgb.png')
    expected = source.image.rotate(-90)

    expect(source.rotate(90)).to be_image_like(expected).with_threshold(0)
  end

  it 'keeps the centre opaque and exposes transparent corners when rotating in place' do
    graphic = described_class.new(make_image(width: 31, height: 31))
    graphic.rotate!(45)

    centre = graphic.image.pixel_color(15, 15)
    corner = graphic.image.pixel_color(0, 0)
    expect([centre.alpha, corner.alpha]).to eq([Magick::QuantumRange, 0])
  end
end
