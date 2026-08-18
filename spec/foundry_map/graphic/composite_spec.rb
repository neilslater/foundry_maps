# frozen_string_literal: true

RSpec.describe "FoundryMap::Graphic#composite" do
  describe "alpha-composite compatibility" do
    subject(:compatibility_required) do
      background.send(:legacy_alpha_composite?, source.image, operator)
    end

    let(:background) { test_graphic("composite/background.png") }
    let(:source) { test_graphic("composite/g_mask_alpha.png") }
    let(:operator) { Magick::ScreenCompositeOp }

    context "with Difference" do
      let(:operator) { Magick::DifferenceCompositeOp }

      it "uses compatibility compositing without probing Screen" do
        expect(FoundryMap::Graphic::Composite).not_to receive(:native_alpha_screen_composite?)
        expect(compatibility_required).to be(true)
      end
    end

    it "uses compatibility compositing for Screen when native alpha Screen is broken" do
      allow(FoundryMap::Graphic::Composite).to receive(:native_alpha_screen_composite?).and_return(false)

      expect(compatibility_required).to be(true)
    end

    it "uses native compositing for Screen when native alpha Screen is correct" do
      allow(FoundryMap::Graphic::Composite).to receive(:native_alpha_screen_composite?).and_return(true)

      expect(compatibility_required).to be(false)
    end

    context "with another operator" do
      let(:operator) { Magick::OverCompositeOp }

      it "does not use compatibility compositing" do
        expect(compatibility_required).to be(false)
      end
    end

    context "without source alpha" do
      let(:source) { test_graphic("composite/d_source_rgb.png") }

      it "does not use compatibility compositing" do
        expect(compatibility_required).to be(false)
      end
    end
  end

  it "accepts an ImageMagick compose operator" do
    background = test_graphic("composite/background.png")
    overlay = test_graphic("composite/a_source_rgba_opaque.png")
    result = background.composite(graphic: overlay, compose: Magick::OverCompositeOp)
    expect(result).to be_a(FoundryMap::Graphic)
  end

  it "rejects an unknown compose operator" do
    background = test_graphic("composite/background.png")
    overlay = test_graphic("composite/a_source_rgba_opaque.png")
    expect do
      background.composite(graphic: overlay, compose: "Missing")
    end.to raise_error(ArgumentError, /Unknown compose operator/)
  end

  subject(:composite) do
    base.composite(graphic: overlay, offset: offset, compose: compose_op, opacity: opacity, mask: mask_arg)
  end

  # Fixtures are in spec/fixtures/composite/*
  #
  let(:folder) { "composite" }

  # Mirrors the original %graphic_of roles
  let(:background) { test_graphic("#{folder}/background.png") }
  let(:rgba_opaque)  { test_graphic("#{folder}/a_source_rgba_opaque.png") }
  let(:rgba_trans) { test_graphic("#{folder}/b_source_rgba_trans.png") }
  let(:rgb_jpg)  { test_graphic("#{folder}/c_source_rgb.jpg") }
  let(:rgb_png)  { test_graphic("#{folder}/d_source_rgb.png") }
  let(:mask_gs_jpg) { test_graphic("#{folder}/e_mask_gs.jpg") }
  let(:mask_gs_png) { test_graphic("#{folder}/f_mask_gs.png") }
  let(:mask_alpha)  { test_graphic("#{folder}/g_mask_alpha.png") }

  # Defaults
  let(:base) { background }
  let(:overlay) { rgba_trans }
  let(:offset) { FoundryMap::Vector.zero }
  let(:compose_op) { "Over" }
  let(:mask_image) { mask_gs_png }
  let(:mask_options) { {} }
  let(:mask_arg) { mask_image ? { graphic: mask_image }.merge(mask_options) : nil }
  let(:opacity) { 100 }
  let(:expected_label) { "basic" }
  let(:expected_composite) { test_graphic("#{folder}/expect_#{expected_label}.png") }
  let(:image_match_threshold) { 0.01 }

  shared_examples "compositing images" do
    it "returns the correctly modified image" do
      expect(composite).to be_image_like(expected_composite).with_threshold(image_match_threshold)
    end
  end

  context "with RGBA overlay" do
    # The default overlay
    context "masked with greyscale PNG" do
      # The default mask_image
      it_behaves_like "compositing images"

      context "with feathering applied" do
        let(:mask_options) { { feather: 10 } }
        let(:expected_label) { "feathered" }

        it_behaves_like "compositing images"
      end

      context "with negated mask" do
        let(:mask_options) { { negate: true } }
        let(:expected_label) { "negate" }

        it_behaves_like "compositing images"
      end

      context "with Difference operator" do
        let(:compose_op) { "Difference" }
        let(:mask_options) { { negate: true } }
        let(:expected_label) { "masked_diff" }

        it_behaves_like "compositing images"
      end

      context "with Multiply operator" do
        let(:compose_op) { "Multiply" }
        let(:mask_options) { { negate: true } }
        let(:expected_label) { "masked_mult" }

        it_behaves_like "compositing images"
      end

      context "with 70% opacity" do
        let(:opacity) { 70 }
        let(:expected_label) { "basic_op70" }

        it_behaves_like "compositing images"
      end

      context "with 60% opacity, negated mask, Difference operator" do
        let(:opacity) { 60 }
        let(:compose_op) { "Difference" }
        let(:mask_options) { { negate: true } }
        let(:expected_label) { "masked_diff_op60" }

        it_behaves_like "compositing images"
      end
    end

    context "masked with greyscale JPEG" do
      let(:mask_image) { mask_gs_jpg }

      it_behaves_like "compositing images"

      context "with feathering applied" do
        let(:mask_options) { { feather: 10 } }
        let(:expected_label) { "feathered" }

        it_behaves_like "compositing images"
      end

      context "with negated mask" do
        let(:mask_options) { { negate: true } }
        let(:expected_label) { "negate" }

        it_behaves_like "compositing images"
      end

      context "with Difference operator" do
        let(:compose_op) { "Difference" }
        let(:mask_options) { { negate: true } }
        let(:expected_label) { "masked_diff" }

        it_behaves_like "compositing images"
      end

      context "with Multiply operator" do
        let(:compose_op) { "Multiply" }
        let(:mask_options) { { negate: true } }
        let(:expected_label) { "masked_mult" }

        it_behaves_like "compositing images"
      end
    end

    context "masked using alpha channel of PNG" do
      let(:mask_image) { mask_alpha }
      let(:mask_options) { { use_alpha: true } }

      it_behaves_like "compositing images"

      context "with feathering applied" do
        let(:mask_options) { { use_alpha: true, feather: 10 } }
        let(:expected_label) { "feathered" }

        it_behaves_like "compositing images"
      end

      context "with negated mask" do
        let(:mask_options) { { use_alpha: true, negate: true } }
        let(:expected_label) { "negate" }

        it_behaves_like "compositing images"
      end

      context "with Difference operator" do
        let(:compose_op) { "Difference" }
        let(:mask_options) { { use_alpha: true, negate: true } }
        let(:expected_label) { "masked_diff" }

        it_behaves_like "compositing images"
      end

      context "with Multiply operator" do
        let(:compose_op) { "Multiply" }
        let(:mask_options) { { use_alpha: true, negate: true } }
        let(:expected_label) { "masked_mult" }

        it_behaves_like "compositing images"
      end

      context "with 50% opacity and feathering" do
        let(:opacity) { 50 }
        let(:mask_options) { { feather: 10, use_alpha: true } }
        let(:expected_label) { "feathered_op50" }

        it_behaves_like "compositing images"
      end
    end

    context "without a mask" do
      let(:mask_image) { nil }

      context "with Multiply operator" do
        let(:compose_op) { "Multiply" }
        let(:expected_label) { "mult" }

        it_behaves_like "compositing images"
      end
    end
  end

  context "with RGBA opaque overlay" do
    let(:overlay) { rgba_opaque }

    context "masked with greyscale PNG" do
      # The default mask_image
      context "with an offset" do
        let(:offset) { FoundryMap::Vector.new(25, 50) }
        let(:expected_label) { "offset" }

        it_behaves_like "compositing images"
      end
    end

    context "masked with greyscale JPEG" do
      let(:mask_image) { mask_gs_jpg }

      context "with an offset" do
        let(:offset) { FoundryMap::Vector.new(25, 50) }
        let(:expected_label) { "offset" }

        it_behaves_like "compositing images"
      end
    end

    context "masked using alpha channel of PNG" do
      let(:mask_image) { mask_alpha }
      let(:mask_options) { { use_alpha: true } }

      context "with an offset" do
        let(:offset) { FoundryMap::Vector.new(25, 50) }
        let(:expected_label) { "offset" }

        it_behaves_like "compositing images"
      end
    end

    context "without a mask image" do
      let(:mask_image) { nil }

      context "with 50% opacity" do
        let(:opacity) { 50 }
        let(:expected_label) { "mix_op50" }

        it_behaves_like "compositing images"
      end
    end
  end

  context "with greyscale PNG overlay" do
    let(:overlay) { mask_gs_png }

    context "with overlay used as a mask (self-masking)" do
      let(:mask_image) { mask_gs_png }
      let(:expected_label) { "self_mask" }

      it_behaves_like "compositing images"

      context "with Screen operator" do
        let(:compose_op) { "Screen" }
        let(:expected_label) { "mask_screen" }

        it_behaves_like "compositing images"
      end
    end

    context "without a mask image" do
      let(:mask_image) { nil }

      context "with Screen operator" do
        let(:compose_op) { "Screen" }
        let(:expected_label) { "screen" }

        it_behaves_like "compositing images"
      end
    end
  end

  context "with alpha PNG overlay" do
    let(:overlay) { mask_alpha }

    context "without a mask image" do
      let(:mask_image) { nil }
      let(:expected_label) { "alpha" }

      it_behaves_like "compositing images"

      context "with 30% opacity and Screen operator" do
        let(:compose_op) { "Screen" }
        let(:opacity) { 30 }
        let(:expected_label) { "screen_op30" }

        it_behaves_like "compositing images"
      end

      context "with Screen operator" do
        let(:compose_op) { "Screen" }
        let(:expected_label) { "screen" }

        it_behaves_like "compositing images"
      end
    end
  end
end
