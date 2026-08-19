# frozen_string_literal: true

RSpec.describe FoundryMap::Placement::Evaluator do
  let(:quantum) { Magick::QuantumRange }
  let(:rules) do
    FoundryMap::Placement::ConflictRules.new(
      layers: %w[a b c],
      disallow_overlap: [%w[a b], %w[b c], %w[a a]]
    )
  end
  subject(:evaluator) { described_class.new(rules:) }

  def blank_layers(width: 2, height: 2)
    %w[a b c].to_h { |layer| [layer, FoundryMap::RasterMask.blank(width:, height:)] }
  end

  def occupied_mask(width: 2, height: 2)
    raster_mask(Array.new(height) { Array.new(width, Magick::QuantumRange) })
  end

  it "reports every conflict in stable pair and orientation order" do
    accumulated = %w[a b c].to_h { |layer| [layer, occupied_mask] }
    candidate = { "a" => occupied_mask, "b" => occupied_mask }
    result = evaluator.evaluate(accumulated:, candidate:, offset: [0, 0])

    expect(result).not_to be_accepted
    expect(result.conflicts.map { |conflict| [conflict.candidate_layer, conflict.accumulated_layer, conflict.pair] })
      .to eq([
               ["a", "b", %w[a b]],
               ["b", "a", %w[a b]],
               ["b", "c", %w[b c]],
               ["a", "a", %w[a a]]
             ])
  end

  it "records at most one conflict per pair orientation" do
    accumulated = blank_layers
    accumulated["b"] = occupied_mask
    result = evaluator.evaluate(accumulated:, candidate: { "a" => occupied_mask }, offset: [0, 0])
    expect(result.conflicts.length).to eq(1)
  end

  it "returns defensive result and pair arrays with value-comparable conflicts" do
    accumulated = blank_layers
    accumulated["b"] = occupied_mask
    result = evaluator.evaluate(accumulated:, candidate: { "a" => occupied_mask }, offset: [0, 0])
    conflict = result.conflicts.first
    same = FoundryMap::Placement::Conflict.new(candidate_layer: "a", accumulated_layer: "b", pair: %w[a b])

    result.conflicts.clear
    conflict.pair.reverse!
    expect(result.conflicts).to eq([same])
    expect(conflict).to eq(same)
    expect(conflict.eql?(same)).to be(true)
    expect(conflict.hash).to eq(same.hash)
    expect(conflict).not_to eq(Object.new)
  end

  it "does not compare contribution layers within the same candidate" do
    result = evaluator.evaluate(accumulated: blank_layers,
                                candidate: { "a" => occupied_mask, "b" => occupied_mask }, offset: [0, 0])
    expect(result).to be_accepted
    expect(result.conflicts).to be_empty
  end

  it "produces symmetric collision verdicts for candidate roles and reversed declarations" do
    forward_rules = FoundryMap::Placement::ConflictRules.new(layers: %w[a b], disallow_overlap: [%w[a b]])
    reverse_rules = FoundryMap::Placement::ConflictRules.new(layers: %w[a b], disallow_overlap: [%w[b a]])
    accumulated_a = { "a" => occupied_mask, "b" => FoundryMap::RasterMask.blank(width: 2, height: 2) }
    accumulated_b = { "a" => FoundryMap::RasterMask.blank(width: 2, height: 2), "b" => occupied_mask }

    expect(described_class.new(rules: forward_rules)
      .evaluate(accumulated: accumulated_b, candidate: { "a" => occupied_mask }, offset: [0, 0])).not_to be_accepted
    expect(described_class.new(rules: forward_rules)
      .evaluate(accumulated: accumulated_a, candidate: { "b" => occupied_mask }, offset: [0, 0])).not_to be_accepted
    expect(described_class.new(rules: reverse_rules)
      .evaluate(accumulated: accumulated_b, candidate: { "a" => occupied_mask }, offset: [0, 0])).not_to be_accepted
  end

  it "supports self-pairs" do
    accumulated = blank_layers
    accumulated["a"] = occupied_mask
    result = evaluator.evaluate(accumulated:, candidate: { "a" => occupied_mask }, offset: [0, 0])
    expect(result.conflicts.map(&:pair)).to eq([%w[a a]])
  end

  it "uses the configured inclusive threshold" do
    low = raster_mask([[quantum / 4]])
    threshold_rules = FoundryMap::Placement::ConflictRules.new(layers: ["a"], disallow_overlap: [%w[a a]])
    accumulated = { "a" => low }
    expect(described_class.new(rules: threshold_rules, threshold: 0.2)
      .evaluate(accumulated:, candidate: { "a" => low }, offset: [0, 0])).not_to be_accepted
    expect(described_class.new(rules: threshold_rules, threshold: 0.3)
      .evaluate(accumulated:, candidate: { "a" => low }, offset: [0, 0])).to be_accepted
  end

  describe "#place!" do
    it "leaves every accumulated mask unchanged on rejection" do
      accumulated = blank_layers
      accumulated["b"] = raster_mask([[quantum, 0], [0, 0]])
      before = accumulated.transform_values { |mask| Array.new(2) { |y| Array.new(2) { |x| mask.value_at(x, y) } } }

      result = evaluator.place!(accumulated:, candidate: { "a" => occupied_mask }, offset: [0, 0])
      after = accumulated.transform_values { |mask| Array.new(2) { |y| Array.new(2) { |x| mask.value_at(x, y) } } }
      expect(result).not_to be_accepted
      expect(after).to eq(before)
    end

    it "maximum-composes every supplied layer after complete acceptance" do
      accumulated = blank_layers
      candidate = {
        "a" => raster_mask([[quantum]]),
        "b" => raster_mask([[quantum / 2, quantum]])
      }
      result = evaluator.place!(accumulated:, candidate:, offset: [1, 1])

      expect(result).to be_accepted
      expect(accumulated["a"].value_at(1, 1)).to eq(1.0)
      expect(accumulated["b"].value_at(1, 1)).to be_within(1.0 / quantum).of(0.5)
      expect(candidate["a"].value_at(0, 0)).to eq(1.0)
    end
  end

  describe "validation" do
    it "rejects invalid rules and thresholds at construction" do
      expect { described_class.new(rules: Object.new) }.to raise_error(ArgumentError, /rules/)
      [-0.1, 1.1, Float::NAN, Float::INFINITY, Complex(1, 0), "0.5"].each do |threshold|
        expect { described_class.new(rules:, threshold:) }.to raise_error(ArgumentError, /threshold/)
      end
    end

    it "requires exactly all accumulated layers, independent of hash order" do
      reversed = blank_layers.to_a.reverse.to_h
      expect(evaluator.evaluate(accumulated: reversed, candidate: {}, offset: [0, 0])).to be_accepted
      expect { evaluator.evaluate(accumulated: blank_layers.except("c"), candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /exactly match/)
      expect do
        evaluator.evaluate(accumulated: blank_layers.merge("extra" => occupied_mask), candidate: {}, offset: [0, 0])
      end
        .to raise_error(ArgumentError, /exactly match/)
    end

    it "rejects non-hash, non-mask, and mismatched accumulated canvases" do
      expect { evaluator.evaluate(accumulated: [], candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /Hash/)
      expect { evaluator.evaluate(accumulated: blank_layers.merge("a" => Object.new), candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /RasterMask/)
      mismatched = blank_layers.merge("a" => FoundryMap::RasterMask.blank(width: 1, height: 2))
      expect { evaluator.evaluate(accumulated: mismatched, candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /identical dimensions/)
    end

    it "rejects non-hash, undeclared, and non-mask candidate contributions" do
      expect { evaluator.evaluate(accumulated: blank_layers, candidate: [], offset: [0, 0]) }
        .to raise_error(ArgumentError, /candidate must be a Hash/)
      expect { evaluator.evaluate(accumulated: blank_layers, candidate: { "other" => occupied_mask }, offset: [0, 0]) }
        .to raise_error(ArgumentError, /undeclared/)
      expect { evaluator.evaluate(accumulated: blank_layers, candidate: { "a" => Object.new }, offset: [0, 0]) }
        .to raise_error(ArgumentError, /candidate values/)
    end

    it "rejects invalid offsets before evaluation or commitment" do
      expect { evaluator.place!(accumulated: blank_layers, candidate: {}, offset: [0.5, 0]) }
        .to raise_error(ArgumentError, /offset/)
    end
  end
end
