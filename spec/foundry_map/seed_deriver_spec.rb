# frozen_string_literal: true

RSpec.describe FoundryMap::SeedDeriver do
  describe ".derive" do
    vectors = [
      [0, "path/meeting", "52884ef74aa725cafcd564bc1ff90825ea81e8823788d31274016251a7a271cc"],
      [123_456_789, "path/branch/0", "a9af110040b649fc3586fdd9eb055e06df1236ced1b456af2508a62ee6a92d43"],
      [123_456_789, "texture/ground", "0df9996f19961f4df2faca5c8750a1530a99396b4167f6ee1793518334d9f5e2"]
    ]

    vectors.each do |root_seed, stream_name, digest|
      it "matches the fixed vector for #{root_seed} and #{stream_name}" do
        derived = described_class.derive(root_seed:, stream_name:)
        expect(derived).to eq(digest.to_i(16))
      end
    end

    it "accepts negative and arbitrarily large Integer root seeds" do
      expect(described_class.derive(root_seed: -1, stream_name: "a")).to be_an(Integer)
      expect(described_class.derive(root_seed: (2**200) + 1, stream_name: "a")).to be_an(Integer)
    end

    it "creates reproducible explicit Random sequences" do
      seed = described_class.derive(root_seed: 42, stream_name: "objects/trees")
      first = Random.new(seed)
      second = Random.new(seed)
      expect(Array.new(5) { first.rand }).to eq(Array.new(5) { second.rand })
    end

    it "keeps named streams reproducible and isolated from consumption" do
      path_seed = described_class.derive(root_seed: 91, stream_name: "path/main")
      texture_seed = described_class.derive(root_seed: 91, stream_name: "texture/ground")
      path_rng = Random.new(path_seed)
      100.times { path_rng.rand }

      expect(texture_seed).not_to eq(path_seed)
      expect(Random.new(texture_seed).rand(1_000_000)).to eq(Random.new(texture_seed).rand(1_000_000))
      expect(described_class.derive(root_seed: 91, stream_name: "path/main")).to eq(path_seed)
    end

    it "does not consume the process-global random stream" do
      srand(12_345)
      expected = [rand, rand]
      srand(12_345)
      first = rand
      described_class.derive(root_seed: 10, stream_name: "path/main")
      expect([first, rand]).to eq(expected)
    end

    it "rejects non-Integer root seeds" do
      expect { described_class.derive(root_seed: 1.0, stream_name: "path") }
        .to raise_error(ArgumentError, /root_seed/)
    end

    it "rejects invalid stream names" do
      [nil, "", "Path", " leading", "has space", "-starts", "has:colon"].each do |stream_name|
        expect { described_class.derive(root_seed: 1, stream_name:) }
          .to raise_error(ArgumentError, /stream_name/)
      end
    end

    it "cannot be instantiated" do
      expect { described_class.new }.to raise_error(NoMethodError)
    end
  end
end
