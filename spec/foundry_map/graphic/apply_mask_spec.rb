# frozen_string_literal: true

RSpec.describe "FoundryMap::Graphic#apply_mask" do
  it "accepts nil feathering" do
    source = test_graphic("apply_mask/a_source_rgba_opaque.png")
    mask = test_graphic("apply_mask/f_mask_gs.png")
    expect(source.apply_mask(graphic: mask, feather: nil)).to be_a(FoundryMap::Graphic)
  end

  # Fixtures are in spec/fixtures/apply_mask/*
  #
  let(:folder) { "apply_mask" }

  let(:bg)       { test_graphic("#{folder}/background.png") }

  let(:orig_a)   { test_graphic("#{folder}/a_source_rgba_opaque.png") }
  let(:orig_b)   { test_graphic("#{folder}/b_source_rgba_trans.png") }
  let(:orig_d)   { test_graphic("#{folder}/d_source_rgb.png") }

  let(:mask_f)   { test_graphic("#{folder}/f_mask_gs.png") }
  let(:mask_g)   { test_graphic("#{folder}/g_mask_alpha.png") }

  let(:expect_a) { test_graphic("#{folder}/expect_a.png") }
  let(:expect_b) { test_graphic("#{folder}/expect_b.png") }

  # Map names to graphics to match the original loop structure
  let(:graphic_of) do
    {
      "a" => orig_a,
      "b" => orig_b,
      "d" => orig_d,
      "f" => mask_f,
      "g" => mask_g
    }
  end

  %w[a b d].each do |oname|
    %w[f g].each do |mname|
      it "applies mask #{mname} correctly to #{oname}" do
        source = graphic_of.fetch(oname)
        mask   = graphic_of.fetch(mname)

        # use_alpha only when mask is 'g' (alpha-based mask)
        use_alpha = (mname == "g")

        im_with_mask = source.apply_mask(graphic: mask, use_alpha: use_alpha)
        result = bg.composite(graphic: im_with_mask)

        expected_img = oname == "b" ? expect_b : expect_a

        expect(result.image).to be_image_like(expected_img)
      end
    end
  end
end
