# frozen_string_literal: true

RSpec.describe FoundryMap::Placement::ConflictRules do
  subject(:rules) do
    described_class.new(layers: %w[path plants trunks], disallow_overlap: [%w[path trunks], %w[trunks trunks]])
  end

  it "retains defensive ordered declarations and answers symmetrically" do
    expect(rules.layers).to eq(%w[path plants trunks])
    expect(rules.disallow_overlap).to eq([%w[path trunks], %w[trunks trunks]])
    expect(rules.conflict?("path", "trunks")).to be(true)
    expect(rules.conflict?("trunks", "path")).to be(true)
    expect(rules.conflict?("trunks", "trunks")).to be(true)
    expect(rules.conflict?("path", "plants")).to be(false)

    rules.layers << "other"
    rules.disallow_overlap.first.reverse!
    expect(rules.layers).to eq(%w[path plants trunks])
    expect(rules.disallow_overlap.first).to eq(%w[path trunks])
  end

  it "copies caller declarations" do
    layers = [+"a", +"b"]
    pairs = [[+"a", +"b"]]
    result = described_class.new(layers:, disallow_overlap: pairs)
    layers.first.replace("changed")
    pairs.first.reverse!
    expect(result.layers).to eq(%w[a b])
    expect(result.disallow_overlap).to eq([%w[a b]])
  end

  it "accepts an empty rule list and self-pairs" do
    expect(described_class.new(layers: ["a"], disallow_overlap: []).conflict?("a", "a")).to be(false)
    expect(described_class.new(layers: ["a"], disallow_overlap: [%w[a a]]).conflict?("a", "a")).to be(true)
  end

  it "rejects malformed or duplicate layer declarations" do
    [nil, "a", [""], ["a", :b]].each do |layers|
      expect { described_class.new(layers:, disallow_overlap: []) }.to raise_error(ArgumentError, /layers/)
    end
    expect { described_class.new(layers: %w[a a], disallow_overlap: []) }
      .to raise_error(ArgumentError, /duplicates/)
  end

  it "rejects malformed and undeclared conflict pairs" do
    expect { described_class.new(layers: %w[a b], disallow_overlap: nil) }
      .to raise_error(ArgumentError, /disallow_overlap/)
    [[], ["a"], %w[a b a], ["a", :b]].each do |pair|
      expect { described_class.new(layers: %w[a b], disallow_overlap: [pair]) }
        .to raise_error(ArgumentError, /pairs/)
    end
    expect { described_class.new(layers: %w[a b], disallow_overlap: [%w[a c]]) }
      .to raise_error(ArgumentError, /undeclared/)
  end

  it "rejects duplicate unordered pairs" do
    expect { described_class.new(layers: %w[a b], disallow_overlap: [%w[a b], %w[b a]]) }
      .to raise_error(ArgumentError, /duplicate unordered/)
    expect { described_class.new(layers: ["a"], disallow_overlap: [%w[a a], %w[a a]]) }
      .to raise_error(ArgumentError, /duplicate unordered/)
  end

  it "rejects queries for undeclared layers" do
    expect { rules.conflict?("missing", "path") }.to raise_error(ArgumentError, /undeclared/)
    expect { rules.conflict?("path", "missing") }.to raise_error(ArgumentError, /undeclared/)
  end
end
