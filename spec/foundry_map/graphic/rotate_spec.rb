# frozen_string_literal: true

RSpec.describe "FoundryMap::Graphic#rotate" do
  subject(:rotated) do
    base.rotate(degrees)
  end

  # Fixtures are in spec/fixtures/rotate/*
  #
  let(:folder) { "rotate" }

  %w[a].each do |input_image|
    context "with image input_#{input_image}.png" do
      let(:base) { test_graphic("#{folder}/input_#{input_image}.png") }

      [0, 30, 60, 90].each do |angle|
        context "with rotation of #{angle} degrees" do
          let(:degrees) { angle }
          let(:expected_rotated) { test_graphic("#{folder}/output_#{input_image}_#{degrees}.png") }

          it "returns the correctly rotated image" do
            expect(rotated).to be_image_like(expected_rotated).with_threshold(0.03)
          end
        end
      end
    end
  end
end
