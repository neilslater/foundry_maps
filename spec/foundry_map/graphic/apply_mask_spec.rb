# frozen_string_literal: true

RSpec.describe FoundryMap::Graphic, '#apply_mask' do
  # Map names to graphics to match the original loop structure
  def graphic_of
    {
      'a' => orig_a,
      'b' => orig_b,
      'd' => orig_d,
      'f' => mask_f,
      'g' => mask_g
    }
  end

  def expect_b = test_graphic("#{folder}/expect_b.png")
  def expect_a = test_graphic("#{folder}/expect_a.png")
  def mask_g = test_graphic("#{folder}/g_mask_alpha.png")
  def mask_f = test_graphic("#{folder}/f_mask_gs.png")
  def orig_d = test_graphic("#{folder}/d_source_rgb.png")
  def orig_b = test_graphic("#{folder}/b_source_rgba_trans.png")
  def orig_a = test_graphic("#{folder}/a_source_rgba_opaque.png")
  def bg = test_graphic("#{folder}/background.png")
  def folder = 'apply_mask'

  it 'accepts nil feathering' do
    source = test_graphic('apply_mask/a_source_rgba_opaque.png')
    mask = test_graphic('apply_mask/f_mask_gs.png')
    expect(source.apply_mask(graphic: mask, feather: nil)).to be_a(described_class)
  end

  %w[a b d].each do |oname|
    %w[f g].each do |mname|
      it "applies mask #{mname} correctly to #{oname}" do
        source = graphic_of.fetch(oname)
        use_alpha = (mname == 'g')
        masked = source.apply_mask(graphic: graphic_of.fetch(mname), use_alpha:)
        expected_img = oname == 'b' ? expect_b : expect_a
        expect(bg.composite(graphic: masked).image).to be_image_like(expected_img)
      end
    end
  end
end
