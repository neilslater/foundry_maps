# frozen_string_literal: true

RSpec.describe FoundryMap::Graphic do
  def with_temp_image(color:)
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'image.png')
      make_image(color:).write(path)
      yield path
    end
  end

  def saved_image_state
    Dir.mktmpdir do |directory|
      source_path = File.join(directory, 'source.png')
      output_path = File.join(directory, 'output.png')
      make_image(color: 'cyan').write(source_path)
      graphic = described_class.load(source_path)
      graphic.save(output_path)
      reloaded = Magick::Image.read(output_path).first
      [image_state(graphic.image), File.exist?(output_path), image_state(reloaded).first]
    end
  end

  def image_state(image)
    [[image.columns, image.rows], rgb_at(image, 0, 0)]
  end

  def dominant_color?(image, channel)
    channels = rgb_at(image, 0, 0)
    channels[channel] > channels[(channel + 1) % 3] && channels[channel] > channels[(channel + 2) % 3]
  end

  describe 'initialization & coercion' do
    it 'coerces from a String file path' do
      with_temp_image(color: 'red') do |path|
        graphic = described_class.new(path)
        red = rgb_at(graphic.image, 0, 0).then { |r, green, blue| r > green && r > blue }
        expect([graphic.image.class, graphic.image.columns, graphic.image.rows, red]).to eq([Magick::Image, 4, 3, true])
      end
    end

    it 'coerces from a Magick::Image (clones by default)' do
      src = make_image(color: 'green')
      graphic = described_class.new(src) # clone: true (default)

      # Mutate the source; Graphic should be unaffected (since it cloned)
      src.pixel_color(0, 0, 'blue')
      actual = [dominant_color?(src, 2), dominant_color?(graphic.image, 1), graphic.image.equal?(src)]
      expect(actual).to eq([true, true, false])
    end

    it 'can keep reference when clone: false' do
      src = make_image(color: 'yellow')
      graphic = described_class.new(src, clone: false)

      # Mutate the source; Graphic should reflect change (same object)
      src.pixel_color(0, 0, 'black')
      black = rgb_at(graphic.image, 0, 0).all?(&:zero?)
      expect([black, graphic.image.equal?(src)]).to eq([true, true])
    end

    it 'coerces from a Magick::ImageList (takes first, cloned by default)' do
      list = Magick::ImageList.new << make_image(color: 'red') << make_image(color: 'blue')
      graphic = described_class.new(list) # clone: true
      red = rgb_at(graphic.image, 0, 0).then { |r, green, blue| r > green && r > blue }
      expect([graphic.image.columns, graphic.image.rows, red, graphic.image.equal?(list.first)])
        .to eq([4, 3, true, false])
    end

    it 'coerces from a FoundryMap::Graphic (cloned by default)' do
      base = described_class.new(make_image(color: 'purple'))
      graphic = described_class.new(base) # clone: true

      # Mutate base; graphic remains unchanged
      base.image.pixel_color(0, 0, 'white')
      actual = [graphic.image.class, graphic.image.equal?(base.image),
                rgb_at(graphic.image, 0, 0) == rgb_at(base.image, 0, 0)]
      expect(actual).to eq([Magick::Image, false, false])
    end

    it 'keeps a Graphic image reference when cloning is disabled' do
      source = described_class.new(make_image)
      expect(described_class.new(source, clone: false).image).to equal(source.image)
    end

    it 'keeps an ImageList image reference when cloning is disabled' do
      list = Magick::ImageList.new << make_image
      expect(described_class.new(list, clone: false).image).to equal(list.first)
    end

    it 'loads a path when cloning is disabled' do
      path = File.join(__dir__, '../fixtures/composite/background.png')
      expect(described_class.new(path, clone: false).image).to be_a(Magick::Image)
    end

    it 'rejects unsupported types with and without cloning' do
      [true, false].each do |clone|
        expect { described_class.new(Object.new, clone:) }.to raise_error(ArgumentError, /Unsupported image type/)
      end
    end

    it 'wraps image read errors as argument errors' do
      expect { described_class.new('/not/a/real/image.png') }.to raise_error(ArgumentError, /Failed to read image/)
    end
  end

  describe '.load and #save' do
    it 'loads from file via .load and saves via #save' do
      (dimensions, color), exists, reloaded_dimensions = saved_image_state
      cyan = color.then { |red, green, blue| green > red && blue > red }
      expect([dimensions, cyan, exists, reloaded_dimensions]).to eq([[4, 3], true, true, [4, 3]])
    end

    # This is really a double-check on the matcher be_image_like
    it 'loads the expected file' do
      expected = test_graphic('composite/background.png')

      graphic = described_class.load(File.join(__dir__, '../fixtures/composite/background.png'))

      expect(graphic).to be_image_like(expected)
    end
  end

  describe '#clone' do
    it 'returns a deep-copied Graphic and image' do
      g1 = described_class.new(make_image(color: 'orange'))
      g2 = g1.clone
      # Mutate clone; original must not change
      g2.image.pixel_color(0, 0, 'black')
      expect([g2.class, g2.equal?(g1), g2.image.class, g2.image.equal?(g1.image), rgb_at(g1.image, 0, 0).all?(&:zero?)])
        .to eq([described_class, false, Magick::Image, false, false])
    end
  end
end
