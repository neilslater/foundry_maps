# frozen_string_literal: true

RSpec.describe FoundryMap::Graphic, '#rotate' do
  %w[a].product([0, 30, 60, 90]).each do |input_image, angle|
    it "rotates input_#{input_image}.png by #{angle} degrees" do
      base = test_graphic("rotate/input_#{input_image}.png")
      expected = test_graphic("rotate/output_#{input_image}_#{angle}.png")
      expect(base.rotate(angle)).to be_image_like(expected).with_threshold(0.03)
    end
  end
end
