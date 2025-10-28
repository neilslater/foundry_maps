# frozen_string_literal: true

require "rmagick"
require "fileutils"
require_relative "../../lib/foundry_map/graphic"

RSpec.describe FoundryMap::Graphic do
  # ---------------------------------------------------------------------------
  # Paths / fixtures
  # ---------------------------------------------------------------------------
  let(:test_folder) { File.expand_path("../fixtures/cut_shape", __dir__) }
  let(:bg_path)   { File.join(test_folder, "background.png") }
  let(:tx1_path)  { File.join(test_folder, "texture_01.png") }

  before do
    unless File.exist?(bg_path) && File.exist?(tx1_path)
      skip <<~MSG
        Missing fixture images.
        Expected:
          - #{bg_path}
          - #{tx1_path}
        You can point the suite at your legacy images with:
          FM_TEST_IMAGES=/path/to/TileComposer/t/05_images rspec
      MSG
    end
  end

  # Mirror the Perl harness: keep a cache of base graphics
  let(:graphic_of) do
    {
      bg:  FoundryMap::Graphic.new(image: bg_path),
      tx1: FoundryMap::Graphic.new(image: tx1_path)
    }
  end

  # ---------------------------------------------------------------------------
  # Helpers (ported from Perl test flow)
  # ---------------------------------------------------------------------------

  # Creates (or loads) expectation; compares; writes diff/result when failing.
  def create_graphic(texture_key, test_name, options = {})
    texture_graphic = graphic_of.fetch(texture_key).clone
    result_name = "cs_#{texture_key}-#{test_name}"

    # Perform cut_shape, respecting flatten flag’s semantics (same as Perl):
    interim_graphic = texture_graphic.cut_shape(**options)

    result_graphic =
      if options[:flatten]
        # cut_shape(flatten: true) mutated texture_graphic in place
        graphic_of[:bg].composite(graphic: texture_graphic, flatten: false)
      else
        graphic_of[:bg].composite(graphic: interim_graphic, flatten: false)
      end

    expect_path = File.join(test_folder, "expect_#{test_name}.png")

    expect_graphic =
      if File.exist?(expect_path)
        FoundryMap::Graphic.new(image: expect_path)
      else
        warn "Auto-passing test #{texture_key}, #{test_name} (creating expectation)"
        g = result_graphic.clone
        g.save_image(expect_path)
        g
      end

    # Compare with RMSE metric and 1% fuzz (same default as Perl example).
    diff_img = cmp_image(result_graphic.image, expect_graphic.image, 1.0, "Cut shape: #{texture_key} / #{test_name}")

    if diff_img
      diff_path   = File.join(test_folder, "diff_#{result_name}.png")
      result_path = File.join(test_folder, "result_#{result_name}.png")
      diff_img.write(diff_path)
      result_graphic.save_image(result_path)
      # Also surface file paths for quick debugging in CI logs
      warn "Wrote diff:   #{diff_path}"
      warn "Wrote result: #{result_path}"
    end
  end

  # Compare two images; return diff image on failure (nil on pass).
  #
  # Uses RMSE (RootMeanSquaredErrorMetric). Threshold is given as percent (0..100).
  def cmp_image(result_img, expect_img, fuzz_percent, example_name)
    # RMagick compare_channel returns [diff_image, metric]
    diff, rmse = expect_img.compare_channel(result_img, Magick::RootMeanSquaredErrorMetric)

    threshold = fuzz_percent.to_f / 100.0
    passed = rmse < threshold

    aggregate_failures(example_name) do
      expect(passed).to be(true), -> {
        "RMSE #{rmse.round(6)} exceeded threshold #{threshold} for #{example_name}"
      }
    end

    passed ? nil : diff
  end

  # ---------------------------------------------------------------------------
  # The tests (ported one-for-one from your .t file)
  # ---------------------------------------------------------------------------

  it "tx1 basic (Rectangle 50,50 -> 75,75) flattened into texture, then compose" do
    create_graphic(:tx1, "basic", { primitive: "Rectangle", points: [[50, 50], [75, 75]], flatten: true })
  end

  it "tx1 basic2 (Rectangle 50,50 -> 175,125) non-flatten result, then compose" do
    create_graphic(:tx1, "basic2", { primitive: "Rectangle", points: [[50, 50], [175, 125]] })
  end

  it "tx1 basic3 (Rectangle 150,150 -> 275,225)" do
    create_graphic(:tx1, "basic3", { primitive: "Rectangle", points: [[150, 150], [275, 225]] })
  end

  it "tx1 basic4 (Rectangle 150,150 -> 275,225) with border 20" do
    create_graphic(:tx1, "basic4", { primitive: "Rectangle", points: [[150, 150], [275, 225]], border: 20 })
  end

  it "tx1 basic5 (RoundRectangle 150,150 -> 275,225, rx=10, ry=8) flatten" do
    create_graphic(:tx1, "basic5", {
      primitive: "RoundRectangle",
      points: [[150, 150], [275, 225]],
      fixed_points: [[10, 8]],
      flatten: true
    })
  end

  it "tx1 basicst (Rectangle) with black edge stroke" do
    create_graphic(:tx1, "basicst", {
      primitive: "Rectangle",
      points: [[50, 50], [75, 75]],
      edge_colour: "black"
    })
  end

  it "tx1 basic3st (Rectangle) with yellow edge stroke" do
    create_graphic(:tx1, "basic3st", {
      primitive: "Rectangle",
      points: [[150, 150], [275, 225]],
      edge_colour: "yellow"
    })
  end

  it "tx1 basic5st (RoundRectangle) with hex stroke, flatten" do
    create_graphic(:tx1, "basic5st", {
      primitive: "RoundRectangle",
      points: [[150, 150], [275, 225]],
      fixed_points: [[10, 8]],
      edge_colour: "#ffff00",
      flatten: true
    })
  end
end
