# frozen_string_literal: true

RSpec.describe "FoundryMap::Graphic#composite / #composite!" do
  let(:folder) { "composite" }

  # Mirrors the original %graphic_of roles
  let(:graphic_of) do
    {
      "bg" => test_graphic("#{folder}/background.png"),
      "a"  => test_graphic("#{folder}/a_source_rgba_opaque.png"),
      "b"  => test_graphic("#{folder}/b_source_rgba_trans.png"),
      "c"  => test_graphic("#{folder}/c_source_rgb.jpg"),
      "d"  => test_graphic("#{folder}/d_source_rgb.png"),
      "e"  => test_graphic("#{folder}/e_mask_gs.jpg"),
      "f"  => test_graphic("#{folder}/f_mask_gs.png"),
      "g"  => test_graphic("#{folder}/g_mask_alpha.png"),
    }
  end

  # Helper to read an expected image
  def expect_img(test_name)
    test_graphic("#{folder}/expect_#{test_name}.png").image
  end

  # Create a result (flattened or not) and compare with expected
  def create_and_expect(flatten:, base_name:, overlay_name:, mask_name:, test_name:, options: {}, mask_options: {})
    base_graphic    = graphic_of.fetch(base_name).clone
    overlay_graphic = (overlay_name == "none" ? nil : graphic_of.fetch(overlay_name))
    mask_graphic    = (mask_name == "none"   ? nil : graphic_of.fetch(mask_name))

    # Translate Perl x/y into Vector offset if provided
    offset =
      if options.key?(:x) || options.key?(:y)
        FoundryMap::Vector.new(options.fetch(:x, 0), options.fetch(:y, 0))
      else
        FoundryMap::Vector.zero
      end

    compose = options[:compose] || "Over"
    opacity = options[:opacity] || 100

    mask_hash =
      if mask_graphic
        { graphic: mask_graphic }.merge(mask_options)
      else
        nil
      end

    # Perform composite
    if flatten == 1
      # Mutating variant to mimic "flatten => 1"
      base_graphic.composite!(
        graphic: overlay_graphic,
        offset: offset,
        compose: compose,
        opacity: opacity,
        mask: mask_hash
      )
      result_image = base_graphic.image

      # base_graphic.save("expect_#{test_name}_new.png")
    else
      result = base_graphic.composite(
        graphic: overlay_graphic,
        offset: offset,
        compose: compose,
        opacity: opacity,
        mask: mask_hash
      )
      result_image = result.image
    end

    expected = expect_img(test_name)
    expect(result_image).to be_image_like(expected), "Composite (#{flatten == 1 ? 'flattened' : 'result'}): #{base_name}, #{overlay_name}, #{mask_name} / #{test_name}"
  end

  it "matches legacy expectations across the composite matrix" do
    # Basic
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "e", test_name: "basic")
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "f", test_name: "basic")
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "g", test_name: "basic", mask_options: { use_alpha: true })

    # Feathered
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "e", test_name: "feathered", mask_options: { feather: 10 })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "f", test_name: "feathered", mask_options: { feather: 10 })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "g", test_name: "feathered", mask_options: { feather: 10, use_alpha: true })

    # Negate
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "e", test_name: "negate", mask_options: { negate: true })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "f", test_name: "negate", mask_options: { negate: true })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "g", test_name: "negate", mask_options: { negate: true, use_alpha: true })

    # Masked Difference
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "e", test_name: "masked_diff", options: { compose: "Difference" }, mask_options: { negate: true })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "f", test_name: "masked_diff", options: { compose: "Difference" }, mask_options: { negate: true })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "g", test_name: "masked_diff", options: { compose: "Difference" }, mask_options: { negate: true, use_alpha: true })

    # Masked Multiply
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "e", test_name: "masked_mult", options: { compose: "Multiply" }, mask_options: { negate: true })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "f", test_name: "masked_mult", options: { compose: "Multiply" }, mask_options: { negate: true })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "g", test_name: "masked_mult", options: { compose: "Multiply" }, mask_options: { negate: true, use_alpha: true })

    # No mask + Multiply (three lines in original; keep all three for parity)
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "none", test_name: "mult", options: { compose: "Multiply" })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "none", test_name: "mult", options: { compose: "Multiply" })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "none", test_name: "mult", options: { compose: "Multiply" })

    # Offset cases (x=25, y=50)
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "a", mask_name: "e", test_name: "offset", options: { x: 25, y: 50 })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "a", mask_name: "f", test_name: "offset", options: { x: 25, y: 50 })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "a", mask_name: "g", test_name: "offset", options: { x: 25, y: 50 }, mask_options: { use_alpha: true })

    # Misc permutations from original
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "f", mask_name: "f", test_name: "self_mask")
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "g", mask_name: "none", test_name: "alpha")
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "f", mask_name: "none", test_name: "screen", options: { compose: "Screen" })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "g", mask_name: "none", test_name: "screen", options: { compose: "Screen" })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "f", mask_name: "f", test_name: "mask_screen", options: { compose: "Screen" })

    # Opacity variants
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "f", test_name: "basic_op70", options: { opacity: 70 })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "b", mask_name: "g", test_name: "feathered_op50", options: { opacity: 50 }, mask_options: { feather: 10, use_alpha: true })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "b", mask_name: "f", test_name: "masked_diff_op60", options: { compose: "Difference", opacity: 60 }, mask_options: { negate: true })
    create_and_expect(flatten: 1, base_name: "bg", overlay_name: "g", mask_name: "none", test_name: "screen_op30", options: { compose: "Screen", opacity: 30 })
    create_and_expect(flatten: 0, base_name: "bg", overlay_name: "a", mask_name: "none", test_name: "mix_op50", options: { opacity: 50 })
  end
end
