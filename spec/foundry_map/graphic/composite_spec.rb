# frozen_string_literal: true

RSpec.describe "FoundryMap::Graphic#composite" do
  subject(:composite) do
    base.composite(graphic: overlay, offset: offset, compose: compose_op, opacity: opacity, mask: mask_arg)
  end

  let(:folder) { "composite" }

  # Mirrors the original %graphic_of roles
  let(:background) { test_graphic("#{folder}/background.png") }
  let(:rgba_opaque)  { test_graphic("#{folder}/a_source_rgba_opaque.png") }
  let(:rgba_trans)  { test_graphic("#{folder}/b_source_rgba_trans.png") }
  let(:rgb_jpg)  { test_graphic("#{folder}/c_source_rgb.jpg") }
  let(:rgb_png)  { test_graphic("#{folder}/d_source_rgb.png") }
  let(:mask_gs_jpg)  { test_graphic("#{folder}/e_mask_gs.jpg") }
  let(:mask_gs_png) { test_graphic("#{folder}/f_mask_gs.png") }
  let(:mask_alpha)  { test_graphic("#{folder}/g_mask_alpha.png") }

  # Helper to read an expected image
  def expect_img(test_name)
    test_graphic("#{folder}/expect_#{test_name}.png").image
  end

  def compose_and_expect(flatten:, base:, overlay:, mask:, expect_name:, compose: "Over", opacity: 100,
                         offset: FoundryMap::Vector.zero, mask_opts: {})
    base = base.clone
    mask_hash = mask ? { graphic: mask }.merge(mask_opts) : nil

    if flatten == 1
      base.composite!(graphic: overlay, offset: offset, compose: compose, opacity: opacity, mask: mask_hash)
      actual = base.image
    else
      result = base.composite(graphic: overlay, offset: offset, compose: compose, opacity: opacity, mask: mask_hash)
      actual = result.image
    end

    expect(actual).to be_image_like(expect_img(expect_name))
  end

  # Defaults
  let(:base) { background }
  let(:overlay) { rgba_trans }
  let(:offset) { FoundryMap::Vector.zero }
  let(:compose_op ) { 'Over' }
  let(:mask_image) { mask_gs_png }
  let(:mask_options) { {} }
  let(:mask_arg) {  mask_image ? { graphic: mask_image }.merge(mask_options) : nil }
  let(:opacity) { 100 }
  let(:expected_label) { "basic" }
  let(:expected_image) {  test_graphic("#{folder}/expect_#{expected_label}.png").image }

  shared_examples 'compositing an overlay' do
    it 'returns the correctly modified image' do
      expect(composite).to be_image_like(expected_image)
    end
  end

  context "with RGBA overlay" do
    # The default overlay
    context "masked with greyscale PNG" do
      # The default mask_image
      it_behaves_like 'compositing an overlay'
    end

    context "masked with greyscale JPEG" do
      let(:mask_image) { mask_gs_jpg }

      it_behaves_like 'compositing an overlay'
    end

    context "masked using alpha channel of PNG mask" do
      let(:mask_image) { mask_alpha }
      let(:mask_options) { { use_alpha: true } }

      it_behaves_like 'compositing an overlay'
    end
  end

  # --------------------------
  # feathered
  # --------------------------
  it "feathered: JPG mask (E) with feather(10)" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: mask_gs_jpg, expect_name: "feathered", mask_opts: { feather: 10 })
  end

  it "feathered: PNG mask (F) with feather(10)" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: mask_gs_png, expect_name: "feathered", mask_opts: { feather: 10 })
  end

  it "feathered: alpha mask (G) with use_alpha + feather(10), flattened" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_alpha, expect_name: "feathered",
                       mask_opts: { feather: 10, use_alpha: true })
  end

  # --------------------------
  # negate
  # --------------------------
  it "negate: JPG mask (E) inverted, flattened" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_gs_jpg, expect_name: "negate", mask_opts: { negate: true })
  end

  it "negate: PNG mask (F) inverted, flattened" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_gs_png, expect_name: "negate", mask_opts: { negate: true })
  end

  it "negate: alpha mask (G) inverted with use_alpha" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: mask_alpha, expect_name: "negate",
                       mask_opts: { negate: true, use_alpha: true })
  end

  # --------------------------
  # masked difference
  # --------------------------
  it "masked_diff: JPG mask (E) inverted, compose Difference" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: mask_gs_jpg, expect_name: "masked_diff", compose: "Difference",
                       mask_opts: { negate: true })
  end

  it "masked_diff: PNG mask (F) inverted, compose Difference" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: mask_gs_png, expect_name: "masked_diff", compose: "Difference",
                       mask_opts: { negate: true })
  end

  it "masked_diff: alpha mask (G) inverted + use_alpha, compose Difference, flattened" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_alpha, expect_name: "masked_diff", compose: "Difference",
                       mask_opts: { negate: true, use_alpha: true })
  end

  # --------------------------
  # masked multiply
  # --------------------------
  it "masked_mult: JPG mask (E) inverted, compose Multiply, flattened" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_gs_jpg, expect_name: "masked_mult", compose: "Multiply",
                       mask_opts: { negate: true })
  end

  it "masked_mult: PNG mask (F) inverted, compose Multiply" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: mask_gs_png, expect_name: "masked_mult", compose: "Multiply",
                       mask_opts: { negate: true })
  end

  it "masked_mult: alpha mask (G) inverted + use_alpha, compose Multiply, flattened" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_alpha, expect_name: "masked_mult", compose: "Multiply",
                       mask_opts: { negate: true, use_alpha: true })
  end

  # --------------------------
  # multiply without mask (parity with Perl's triple)
  # --------------------------
  it "mult: no mask, compose Multiply (result image)" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: nil, expect_name: "mult", compose: "Multiply")
  end

  it "mult: no mask, compose Multiply (flattened #1)" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: nil, expect_name: "mult", compose: "Multiply")
  end

  it "mult: no mask, compose Multiply (flattened #2)" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: nil, expect_name: "mult", compose: "Multiply")
  end

  # --------------------------
  # offset (x=25,y=50)
  # --------------------------
  it "offset: RGBA (opaque) over background with JPG mask (E), flattened (offset 25,50)" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_opaque, mask: mask_gs_jpg, expect_name: "offset",
                       offset: FoundryMap::Vector.new(25, 50))
  end

  it "offset: RGBA (opaque) over background with PNG mask (F), flattened (offset 25,50)" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_opaque, mask: mask_gs_png, expect_name: "offset",
                       offset: FoundryMap::Vector.new(25, 50))
  end

  it "offset: RGBA (opaque) over background with alpha mask (G, use_alpha) (offset 25,50)" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_opaque, mask: mask_alpha, expect_name: "offset",
                       offset: FoundryMap::Vector.new(25, 50), mask_opts: { use_alpha: true })
  end

  # --------------------------
  # misc permutations
  # --------------------------
  it "self_mask: overlay F masked by F (result image)" do
    compose_and_expect(flatten: 0, base: background, overlay: mask_gs_png, mask: mask_gs_png, expect_name: "self_mask")
  end

  it "alpha: overlay G directly (flattened)" do
    compose_and_expect(flatten: 1, base: background, overlay: mask_alpha, mask: nil, expect_name: "alpha")
  end

  it "screen: overlay F with compose Screen (result image)" do
    compose_and_expect(flatten: 0, base: background, overlay: mask_gs_png, mask: nil, expect_name: "screen", compose: "Screen")
  end

  it "screen: overlay G with compose Screen (flattened)" do
    compose_and_expect(flatten: 1, base: background, overlay: mask_alpha, mask: nil, expect_name: "screen", compose: "Screen")
  end

  it "mask_screen: overlay F masked by F, compose Screen (result image)" do
    compose_and_expect(flatten: 0, base: background, overlay: mask_gs_png, mask: mask_gs_png, expect_name: "mask_screen", compose: "Screen")
  end

  # --------------------------
  # opacity variants
  # --------------------------
  it "basic_op70: masked by F, 70% opacity (flattened)" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_gs_png, expect_name: "basic_op70", opacity: 70)
  end

  it "feathered_op50: alpha mask (G, use_alpha) with feather(10), 50% opacity (flattened)" do
    compose_and_expect(flatten: 1, base: background, overlay: rgba_trans, mask: mask_alpha, expect_name: "feathered_op50", opacity: 50,
                       mask_opts: { feather: 10, use_alpha: true })
  end

  it "masked_diff_op60: inverted PNG mask (F), compose Difference, 60% opacity (result image)" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_trans, mask: mask_gs_png, expect_name: "masked_diff_op60",
                       compose: "Difference", opacity: 60, mask_opts: { negate: true })
  end

  it "screen_op30: overlay G, compose Screen, 30% opacity (flattened)" do
    compose_and_expect(flatten: 1, base: background, overlay: mask_alpha, mask: nil, expect_name: "screen_op30", compose: "Screen",
                       opacity: 30)
  end

  it "mix_op50: no mask, 50% opacity (result image)" do
    compose_and_expect(flatten: 0, base: background, overlay: rgba_opaque, mask: nil, expect_name: "mix_op50", opacity: 50)
  end
end
