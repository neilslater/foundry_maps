# frozen_string_literal: true

require "simplecov"

SimpleCov.start do
  enable_coverage :branch
  primary_coverage :branch
  minimum_coverage line: 95, branch: 95
  add_filter "/spec/"
end

require "foundry_map"
require "tmpdir"

FIXTURE_DIR = File.join(__dir__, "fixtures")

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end

# Small helper to make a solid-color image
def make_image(width: 4, height: 3, color: "red")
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

RSpec::Matchers.define :be_image_like do |expected|
  # Options:
  #   threshold: 0.01   # RMSE threshold (0.01 = 1%), like the Perl test default
  #   write_diff_to: nil  # optional file path to write the diff image on failure
  #
  match do |actual|
    @threshold = @threshold.nil? ? 0.01 : @threshold

    @actual_img   = coerce_to_image(actual)
    @expected_img = coerce_to_image(expected)

    # Size must match
    if @actual_img.columns != @expected_img.columns || @actual_img.rows != @expected_img.rows
      @size_mismatch = true
      next false
    end

    # Compare using RMSE (RootMeanSquaredErrorMetric)
    @diff_img, @rmse = @expected_img.compare_channel(@actual_img, Magick::RootMeanSquaredErrorMetric)

    pass = @rmse <= @threshold
    if !pass && @write_diff_to
      begin
        @diff_img.write(@write_diff_to)
      rescue StandardError => e
        @diff_write_error = e
      end
    end
    pass
  end

  chain :with_threshold do |value|
    @threshold = value
  end

  chain :write_diff_to do |path|
    @write_diff_to = path
  end

  failure_message do
    if @size_mismatch
      "image sizes differ: expected #{@expected_img.columns}x#{@expected_img.rows}, " \
        "got #{@actual_img.columns}x#{@actual_img.rows}"
    else
      msg = "expected images to be similar (RMSE ≤ #{@threshold}), " \
            "but RMSE was #{@rmse.round(6)}"
      msg += " (diff written to #{@write_diff_to})" if @write_diff_to && !@diff_write_error
      msg += " (failed to write diff: #{@diff_write_error.message})" if @diff_write_to && @diff_write_error
      msg
    end
  end

  failure_message_when_negated do
    "expected images NOT to be similar (RMSE ≤ #{@threshold}), but RMSE was #{@rmse.round(6)}"
  end

  description do
    "be image-like (RMSE ≤ #{@threshold || 0.01})"
  end

  # Allow expected/actual as:
  # - Magick::Image
  # - FoundryMap::Graphic (uses #image)
  # - String path (read via Magick::Image.read)
  def coerce_to_image(obj)
    case obj
    when Magick::Image
      obj
    when defined?(FoundryMap::Graphic) && FoundryMap::Graphic
      obj.image
    when String
      Magick::Image.read(obj).first
    else
      raise ArgumentError, "Unsupported image type for comparison: #{obj.class}"
    end
  end
end
