# frozen_string_literal: true

RSpec.describe FoundryMap::TexturePlane do
  subject(:plane) { described_class.new(tile:, origin:) }

  let(:tile) { patterned_tile }
  let(:origin) { [0, 0] }
  let(:quantum) { Magick::QuantumRange }

  def patterned_tile
    image = Magick::Image.new(3, 2) { |canvas| canvas.background_color = 'transparent' }
    image.alpha(Magick::ActivateAlphaChannel)
    %w[#ff0000 #00ff00 #0000ff #ffff00 #ff00ff #00ffff].each_with_index do |color, index|
      image.pixel_color(index % 3, index / 3, color)
    end
    image
  end

  def color_names(graphic)
    image = graphic.image
    image.rows.times.map { |row| color_names_in_row(image, row) }
  end

  def color_names_in_row(image, row)
    colors_by_rgb = {
      [quantum, 0, 0] => :red,
      [0, quantum, 0] => :green,
      [0, 0, quantum] => :blue,
      [quantum, quantum, 0] => :yellow,
      [quantum, 0, quantum] => :magenta,
      [0, quantum, quantum] => :cyan
    }

    image.columns.times.map { |column| colors_by_rgb.fetch(rgb_at(image, column, row)) }
  end

  describe '#window' do
    it 'renders the tile at the plane origin' do
      result = plane.window(x: 0, y: 0, width: 3, height: 2)

      expect(color_names(result)).to eq(
        [%i[red green blue], %i[yellow magenta cyan]]
      )
    end

    it 'renders windows smaller than and not divisible by the tile' do
      result = plane.window(x: 1, y: 1, width: 5, height: 3)

      expect(color_names(result)).to eq(
        [
          %i[magenta cyan yellow magenta cyan],
          %i[green blue red green blue],
          %i[magenta cyan yellow magenta cyan]
        ]
      )
    end

    it 'uses mathematical modulo for negative coordinates' do
      result = plane.window(x: -1, y: -1, width: 4, height: 3)

      expect(color_names(result)).to eq(
        [
          %i[cyan yellow magenta cyan],
          %i[blue red green blue],
          %i[cyan yellow magenta cyan]
        ]
      )
    end

    it 'applies a non-zero origin to the pixel mapping' do
      shifted_plane = described_class.new(tile:, origin: { x: 2, y: -1 })

      result = shifted_plane.window(x: 1, y: 0, width: 4, height: 2)

      expect(color_names(result)).to eq(
        [%i[cyan yellow magenta cyan], %i[blue red green blue]]
      )
    end

    it 'makes independently rendered overlapping windows agree' do
      first = plane.window(x: -2, y: 1, width: 5, height: 4)
      second = plane.window(x: 0, y: 2, width: 4, height: 3)

      first_overlap = first.image.export_pixels(2, 1, 3, 3, 'RGBA')
      second_overlap = second.image.export_pixels(0, 0, 3, 3, 'RGBA')

      expect(first_overlap).to eq(second_overlap)
    end

    it 'preserves partial alpha exactly' do
      alpha_tile = Magick::Image.new(2, 1) { |canvas| canvas.background_color = 'transparent' }
      alpha_tile.alpha(Magick::ActivateAlphaChannel)
      alpha_tile.pixel_color(0, 0, Magick::Pixel.new(quantum, 0, 0, quantum / 2))
      alpha_tile.pixel_color(1, 0, Magick::Pixel.new(0, 0, quantum, quantum))

      result = described_class.new(tile: alpha_tile).window(x: 0, y: 0, width: 3, height: 1)

      expect(result.image.export_pixels(0, 0, 3, 1, 'RGBA')).to eq(
        [
          quantum, 0, 0, quantum / 2,
          0, 0, quantum, quantum,
          quantum, 0, 0, quantum / 2
        ]
      )
    end

    it 'copies its tile and does not mutate it or prior results' do
      original_pixels = tile.export_pixels(0, 0, 3, 2, 'RGBA')
      first = plane.window(x: 0, y: 0, width: 4, height: 3)
      tile.pixel_color(0, 0, 'black')
      first.image.pixel_color(0, 0, 'white')

      second = plane.window(x: 0, y: 0, width: 4, height: 3)

      expect(second.image.export_pixels(0, 0, 3, 2, 'RGBA')).to eq(original_pixels)
    end

    it 'rejects invalid coordinates and dimensions' do
      expect { plane.window(x: 0.0, y: 0, width: 1, height: 1) }.to raise_error(ArgumentError, /x must/)
      expect { plane.window(x: 0, y: '0', width: 1, height: 1) }.to raise_error(ArgumentError, /y must/)
      expect { plane.window(x: 0, y: 0, width: 0, height: 1) }.to raise_error(ArgumentError, /width must/)
      expect { plane.window(x: 0, y: 0, width: 1, height: -1) }.to raise_error(ArgumentError, /height must/)
      expect { plane.window(x: 0, width: 1, height: 1) }.to raise_error(ArgumentError, /missing.*y/)
      expect { plane.window(x: 0, y: 0, z: 0, width: 1, height: 1) }.to raise_error(ArgumentError, /unknown/)
    end
  end

  describe '.new' do
    it 'accepts the graphic input forms supported by Graphic' do
      graphic = FoundryMap::Graphic.new(tile)
      image_list = Magick::ImageList.new << tile
      path = File.join(FIXTURE_DIR, 'drop_shadow/b_object.png')

      dimensions = [tile, graphic, image_list, path].map do |input|
        described_class.new(tile: input).window(x: 0, y: 0, width: 2, height: 2).image.then do |image|
          [image.columns, image.rows]
        end
      end

      expect(dimensions).to eq([[2, 2], [2, 2], [2, 2], [2, 2]])
    end

    it 'accepts integer-valued Vector origin components' do
      vector_plane = described_class.new(tile:, origin: FoundryMap::Vector.new(-2, 3))

      expect(color_names(vector_plane.window(x: -2, y: 3, width: 3, height: 2))).to eq(
        [%i[red green blue], %i[yellow magenta cyan]]
      )
    end

    it 'rejects an empty image list and invalid tile input' do
      expect { described_class.new(tile: Magick::ImageList.new) }.to raise_error(ArgumentError, /contain an image/)
      expect { described_class.new(tile: Object.new) }.to raise_error(ArgumentError, /Unsupported image type/)
    end

    it 'rejects malformed or non-integer origins' do
      expect { described_class.new(tile:, origin: [1]) }.to raise_error(ArgumentError, /exactly two/)
      expect { described_class.new(tile:, origin: { x: 1 }) }.to raise_error(ArgumentError, /x and y/)
      expect { described_class.new(tile:, origin: [1.5, 2]) }.to raise_error(ArgumentError, /finite integers/)
      expect { described_class.new(tile:, origin: '0,0') }.to raise_error(ArgumentError, /origin must be/)
    end
  end
end
