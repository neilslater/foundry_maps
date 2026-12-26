# frozen_string_literal: true

unless ENV['FOUNDRY_MAP_DISABLE_SIMPLECOV'] == '1'
  require 'simplecov'

  SimpleCov.start do
    enable_coverage :branch
    primary_coverage :branch
    minimum_coverage line: 95, branch: 95
    skip '/spec/'
  end
end

require 'foundry_map'
require 'tmpdir'
require_relative 'support/image_matchers'
require_relative 'support/json_matchers'

native = File.expand_path("../ext/woodland/woodland_native.#{RbConfig::CONFIG.fetch('DLEXT')}", __dir__)
abort "Expected #{native}. Run bundle exec rake compile." unless $LOADED_FEATURES.include?(native)

FIXTURE_DIR = File.join(__dir__, 'fixtures')

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end

# Small helper to make a solid-color image
def make_image(width: 4, height: 3, color: 'red')
  Magick::Image.new(width, height) { |im| im.background_color = color }
end

# Read pixel color components as integers
def rgb_at(image, x_offset, y_offset)
  px = image.pixel_color(x_offset, y_offset)
  [px.red, px.green, px.blue]
end

def test_graphic(path)
  FoundryMap::Graphic.load(File.join(FIXTURE_DIR, path))
end

# Build a greyscale image from row-major integer quantum samples.
def greyscale_image(rows)
  height = rows.length
  width = rows.fetch(0).length
  image = Magick::Image.new(width, height) { |canvas| canvas.background_color = 'black' }
  image.colorspace = Magick::GRAYColorspace
  image.import_pixels(0, 0, width, height, 'I', rows.flatten)
  image
end

# Build a RasterMask from row-major integer quantum samples.
def raster_mask(rows)
  FoundryMap::RasterMask.new(greyscale_image(rows))
end
