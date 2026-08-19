# frozen_string_literal: true

RSpec.describe FoundryMap::PlacementTransform do
  def expect_vector(actual, x_value, y_value, epsilon: 1e-9)
    expect(actual.x).to be_within(epsilon).of(x_value)
    expect(actual.y).to be_within(epsilon).of(y_value)
  end

  it "maps the measured right-of-centre point visually counter-clockwise" do
    transform = described_class.new(anchor: [5, 5], destination: [5, 5], rotation_degrees: 90)
    expect_vector(transform.apply([8, 5]), 5, 2)
  end

  it "accepts strict Vector, array, and symbol/string hash point shapes" do
    expect_vector(described_class.new(anchor: FoundryMap::Vector.new(1, 1), destination: { "x" => 4, "y" => 5 },
                                      rotation_degrees: 0).apply({ x: 2, y: 3 }), 5, 7)
    expect_vector(described_class.new(anchor: { x: 1, "y" => 1 }, destination: [4, 5],
                                      rotation_degrees: 0.0).apply(FoundryMap::Vector.new(2, 3)), 5, 7)
  end

  it "keeps graphic, mask, transformed point, and wall endpoint aligned at cardinal rotations" do
    anchor = FoundryMap::Vector.new(5, 5)
    local_marker = FoundryMap::Vector.new(8, 5)
    destination = FoundryMap::Vector.new(20, 20)

    graphic_image = Magick::Image.new(11, 11) { |canvas| canvas.background_color = "transparent" }
    graphic_image.alpha(Magick::ActivateAlphaChannel)
    graphic_image.pixel_color(local_marker.x, local_marker.y, "red")
    mask_image = Magick::Image.new(11, 11) { |canvas| canvas.background_color = "transparent" }
    mask_image.alpha(Magick::ActivateAlphaChannel)
    mask_image.pixel_color(local_marker.x, local_marker.y, "white")
    mask_image.colorspace = Magick::GRAYColorspace

    [0, 90, 180, 270].each do |degrees|
      transform = described_class.new(anchor:, destination:, rotation_degrees: degrees)
      transformed = transform.apply(local_marker)
      top_left = destination - anchor

      rotated_graphic = FoundryMap::Graphic.new(graphic_image).rotate(degrees).image
      graphic_marker = find_brightest_pixel(rotated_graphic)
      rotated_mask_image = FoundryMap::Graphic.new(mask_image).rotate(degrees).image
      rotated_mask_image.colorspace = Magick::GRAYColorspace
      rotated_mask = FoundryMap::RasterMask.new(rotated_mask_image)
      mask_marker = brightest_mask_pixel(rotated_mask)
      wall = FoundryMap::WallSegment.new(c_start: destination, c_end: transformed)

      expected_local = (transformed - top_left).round.to_a
      expect(graphic_marker).to eq(expected_local)
      expect(mask_marker).to eq(expected_local)
      expect(wall.c.last(2)).to eq(transformed.round.to_a)
    end
  end

  it "does not round transformed coordinates" do
    transform = described_class.new(anchor: [0, 0], destination: [0.25, 0.75], rotation_degrees: 45)
    result = transform.apply([1, 0])
    expect(result.x).not_to eq(result.x.round)
    expect(result.y).not_to eq(result.y.round)
  end

  it "rejects unsupported, incomplete, non-numeric, and non-finite points" do
    invalid_points = [nil, 1, [1], [1, 2, 3], [1, "2"], { x: 1 }, { y: 2 },
                      { x: Float::INFINITY, y: 1 }, { "x" => 1, "y" => Float::NAN }]
    invalid_points.each do |point|
      expect { described_class.new(anchor: point, destination: [0, 0], rotation_degrees: 0) }
        .to raise_error(ArgumentError, /anchor/)
      expect do
        described_class.new(anchor: [0, 0], destination: [0, 0], rotation_degrees: 0).apply(point)
      end.to raise_error(ArgumentError, /point/)
    end
  end

  it "rejects invalid destinations and rotation angles" do
    expect { described_class.new(anchor: [0, 0], destination: Object.new, rotation_degrees: 0) }
      .to raise_error(ArgumentError, /destination/)
    [Float::INFINITY, Float::NAN, Complex(1, 0), "90"].each do |rotation_degrees|
      expect { described_class.new(anchor: [0, 0], destination: [0, 0], rotation_degrees:) }
        .to raise_error(ArgumentError, /rotation_degrees/)
    end
  end

  def find_brightest_pixel(image)
    best = nil
    image.each_pixel do |pixel, x, y|
      score = pixel.red + pixel.green + pixel.blue
      best = [score, x, y] if best.nil? || score > best.first
    end
    best.last(2)
  end

  def brightest_mask_pixel(mask)
    coordinates = (0...mask.height).flat_map { |y| (0...mask.width).map { |x| [x, y] } }
    coordinates.max_by { |x, y| mask.value_at(x, y) }
  end
end
