# frozen_string_literal: true

RSpec.describe ImageMatcherSupport do
  let(:quantum) { Magick::QuantumRange }

  def rgba_image(width: 2, height: 2, color: 'black', alpha: Magick::QuantumRange)
    image = Magick::Image.new(width, height) { |canvas| canvas.background_color = color }
    image.alpha(Magick::ActivateAlphaChannel)
    image.import_pixels(0, 0, width, height, 'A', Array.new(width * height, alpha))
    image
  end

  def encoded_equivalence_results
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'encoded.png')
      image = rgba_image(color: '#336699')
      image.write(path) { |settings| settings.compression = Magick::ZipCompression }
      [be_image_like(image).matches?(path), be_image_like(path).matches?(FoundryMap::Graphic.new(image))]
    end
  end

  def image_snapshot(image)
    [image.colorspace, image.export_pixels(0, 0, 2, 1, 'I')]
  end

  def diagnostic_state
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'difference.png')
      matcher = be_image_like(make_image(color: 'white')).write_diff_to(path)
      [matcher.matches?(make_image(color: 'black')), File.exist?(path), matcher.failure_message]
    end
  end

  it 'accepts paths, Magick images, and Graphics with equivalent decoded pixels' do
    expect(encoded_equivalence_results).to eq([true, true])
  end

  it 'allows a controlled per-channel difference below the configured threshold' do
    expected = rgba_image(width: 10, height: 10)
    actual = expected.copy
    actual.pixel_color(0, 0, 'red')
    expect(actual).to be_image_like(expected).with_threshold(0.11)
  end

  it 'requires total and every individual channel RMSE to pass' do
    expected = rgba_image(width: 2, height: 2, alpha: quantum)
    actual = expected.copy
    actual.import_pixels(0, 0, 1, 1, 'A', [0])
    matcher = be_image_like(expected).with_threshold(0.3)
    expect([matcher.matches?(actual), matcher.failure_message]).to match([false, include('total=0.25', 'alpha=0.5')])
  end

  it 'rejects RGB inversion, alpha inversion, and dimension changes' do
    size_matcher = be_image_like(make_image(width: 1, height: 1))
    results = [be_image_like(make_image(color: 'black')).matches?(make_image(color: 'white')),
               be_image_like(rgba_image(alpha: quantum)).matches?(rgba_image(alpha: 0)),
               size_matcher.matches?(make_image(width: 2, height: 1)), size_matcher.failure_message]
    expect(results).to match([false, false, false, include('image sizes differ')])
  end

  it 'treats missing alpha as opaque without activating the source' do
    rgb = make_image(width: 2, height: 2, color: 'red')
    opaque = rgba_image(width: 2, height: 2, color: 'red', alpha: quantum)
    original_has_alpha = rgb.alpha?
    results = [be_image_like(opaque).matches?(rgb), be_image_like(rgba_image(color: 'red', alpha: 0)).matches?(rgb),
               rgb.alpha?]
    expect(results).to eq([true, false, original_has_alpha])
  end

  it 'does not mutate colorspace or pixels of either input' do
    expected = greyscale_image([[0, quantum]])
    actual = expected.copy
    snapshots = [image_snapshot(expected), image_snapshot(actual)]
    results = [be_image_like(expected).matches?(actual), image_snapshot(expected), image_snapshot(actual)]
    expect(results).to eq([true, *snapshots])
  end

  it 'writes an optional diagnostic difference without changing failure' do
    expect(diagnostic_state).to match([false, true, include('diff written')])
  end

  it 'still reports comparison failure when diagnostic writing fails' do
    matcher = be_image_like(make_image(color: 'white')).write_diff_to('/not/a/real/directory/difference.png')
    result = matcher.matches?(make_image(color: 'black'))
    expect([result, matcher.failure_message]).to match([false, include('failed to write diff')])
  end

  it 'supports negative expectations and a useful description' do
    matcher = be_image_like(make_image(color: 'black'))
    result = matcher.matches?(make_image(color: 'black'))
    expect([result, matcher.failure_message_when_negated, matcher.description])
      .to match([true, include('not to be similar'), include('RGBA RMSE')])
  end

  it 'rejects unsupported image values' do
    expect { be_image_like(make_image).matches?(Object.new) }.to raise_error(ArgumentError, /Unsupported/)
  end

  it 'rejects invalid thresholds' do
    [-0.1, 1.1, Float::NAN, Float::INFINITY, Complex(1, 0), '0.1'].each do |threshold|
      expect { be_image_like(make_image).with_threshold(threshold).matches?(make_image) }
        .to raise_error(ArgumentError, /threshold/)
    end
  end
end
