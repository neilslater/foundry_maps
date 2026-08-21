# frozen_string_literal: true

RSpec.describe FoundryMap::PlacementTransform do
  def expect_vector(actual, x_value, y_value, epsilon: 1e-9)
    expect([actual.x, actual.y]).to match([be_within(epsilon).of(x_value), be_within(epsilon).of(y_value)])
  end

  def marker_image(color, degrees)
    image = Magick::Image.new(11, 11) { |canvas| canvas.background_color = 'transparent' }
    image.alpha(Magick::ActivateAlphaChannel)
    image.pixel_color(8, 5, color)
    FoundryMap::Graphic.new(image).rotate(degrees).image
  end

  def rotated_mask_marker(degrees)
    image = marker_image('white', degrees)
    image.colorspace = Magick::GRAYColorspace
    brightest_mask_pixel(FoundryMap::RasterMask.new(image))
  end

  def alignment_points
    { anchor: FoundryMap::Vector.new(5, 5), marker: FoundryMap::Vector.new(8, 5),
      destination: FoundryMap::Vector.new(20, 20) }
  end

  def transformed_marker(points, degrees)
    described_class.new(anchor: points[:anchor], destination: points[:destination],
                        rotation_degrees: degrees).apply(points[:marker])
  end

  def alignment_actual(points, transformed, degrees)
    wall = FoundryMap::WallSegment.new(c_start: points[:destination], c_end: transformed)
    [find_brightest_pixel(marker_image('red', degrees)), rotated_mask_marker(degrees), wall.c.last(2)]
  end

  def alignment_state(degrees)
    points = alignment_points
    transformed = transformed_marker(points, degrees)
    expected_local = (transformed - (points[:destination] - points[:anchor])).round.to_a
    [alignment_actual(points, transformed, degrees), [expected_local, expected_local, transformed.round.to_a]]
  end

  def transform_point(point)
    described_class.new(anchor: [0, 0], destination: [0, 0], rotation_degrees: 0).apply(point)
  end

  it 'maps the measured right-of-centre point visually counter-clockwise' do
    transform = described_class.new(anchor: [5, 5], destination: [5, 5], rotation_degrees: 90)
    expect_vector(transform.apply([8, 5]), 5, 2)
  end

  it 'accepts strict Vector, array, and symbol/string hash point shapes' do
    first = described_class.new(anchor: FoundryMap::Vector.new(1, 1), destination: { 'x' => 4, 'y' => 5 },
                                rotation_degrees: 0).apply({ x: 2, y: 3 })
    second = described_class.new(anchor: { x: 1, 'y' => 1 }, destination: [4, 5],
                                 rotation_degrees: 0.0).apply(FoundryMap::Vector.new(2, 3))
    expect([first, second]).to eq([FoundryMap::Vector.new(5, 7), FoundryMap::Vector.new(5, 7)])
  end

  [0, 90, 180, 270].each do |degrees|
    it "keeps graphic, mask, point, and wall aligned at #{degrees} degrees" do
      actual, expected = alignment_state(degrees)
      expect(actual).to eq(expected)
    end
  end

  it 'does not round transformed coordinates' do
    transform = described_class.new(anchor: [0, 0], destination: [0.25, 0.75], rotation_degrees: 45)
    result = transform.apply([1, 0])
    expect([result.x == result.x.round, result.y == result.y.round]).to eq([false, false])
  end

  it 'rejects unsupported, incomplete, non-numeric, and non-finite anchors' do
    invalid_points = [nil, 1, [1], [1, 2, 3], [1, '2'], { x: 1 }, { y: 2 },
                      { x: Float::INFINITY, y: 1 }, { 'x' => 1, 'y' => Float::NAN }]
    invalid_points.each do |point|
      expect { described_class.new(anchor: point, destination: [0, 0], rotation_degrees: 0) }
        .to raise_error(ArgumentError, /anchor/)
    end
  end

  it 'rejects unsupported, incomplete, non-numeric, and non-finite applied points' do
    invalid_points = [nil, 1, [1], [1, 2, 3], [1, '2'], { x: 1 }, { y: 2 },
                      { x: Float::INFINITY, y: 1 }, { 'x' => 1, 'y' => Float::NAN }]
    invalid_points.each do |point|
      expect { transform_point(point) }.to raise_error(ArgumentError, /point/)
    end
  end

  it 'rejects invalid destinations' do
    expect { described_class.new(anchor: [0, 0], destination: Object.new, rotation_degrees: 0) }
      .to raise_error(ArgumentError, /destination/)
  end

  it 'rejects invalid rotation angles' do
    [Float::INFINITY, Float::NAN, Complex(1, 0), '90'].each do |rotation_degrees|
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
