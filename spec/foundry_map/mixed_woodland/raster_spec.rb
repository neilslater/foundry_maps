# frozen_string_literal: true

RSpec.describe FoundryMap::MixedWoodland::Raster do
  it 'keeps the exact samples and signed bounds on a quarter turn', :aggregate_failures do
    mask = described_class.gray(2, [13, 41, 50, 120].pack('C*'))
    image, left, top = described_class.rotate(mask, [0, 0], 90)
    expect([left, top]).to eq([0, -2])
    expect(described_class.bytes(image).bytes).to eq([41, 120, 13, 50])
  end

  it 'preserves the anchor including a half-sample offset at difficulty resolution' do
    mask = described_class.gray(2, "\xff".b * 4)
    image, left, top = described_class.rotate(mask, [10, 10], 0, destination: [15, 25], scale: 10)
    expect(image.pixel_color(1 - left, 2 - top).red).to be > Magick::QuantumRange / 2
  end

  it 'expands arbitrary rotations and samples transparent black outside the source', :aggregate_failures do
    source = make_image(width: 100, height: 100, color: 'transparent')
    source.composite!(make_image(width: 100, height: 100), 0, 0, Magick::OverCompositeOp)
    image, x, y = described_class.rotate(source, [50, 50], 45)
    expect([x, y]).to eq([-75, -75])
    expect(image.pixel_color(0, 0).alpha).to eq(0)
  end
end
