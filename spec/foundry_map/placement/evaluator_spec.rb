# frozen_string_literal: true

RSpec.describe FoundryMap::Placement::Evaluator do
  subject(:evaluator) { described_class.new(rules:) }

  let(:quantum) { Magick::QuantumRange }
  let(:rules) do
    FoundryMap::Placement::ConflictRules.new(
      layers: %w[a b c],
      disallow_overlap: [%w[a b], %w[b c], %w[a a]]
    )
  end

  def blank_layers(width: 2, height: 2)
    %w[a b c].to_h { |layer| [layer, FoundryMap::RasterMask.blank(width:, height:)] }
  end

  def occupied_mask(width: 2, height: 2)
    raster_mask(Array.new(height) { Array.new(width, Magick::QuantumRange) })
  end

  def single_conflict_result
    accumulated = blank_layers
    accumulated['b'] = occupied_mask
    evaluator.evaluate(accumulated:, candidate: { 'a' => occupied_mask }, offset: [0, 0])
  end

  def threshold_verdict?(threshold)
    low = raster_mask([[quantum / 4]])
    selected_rules = FoundryMap::Placement::ConflictRules.new(layers: ['a'], disallow_overlap: [%w[a a]])
    described_class.new(rules: selected_rules, threshold:)
                   .evaluate(accumulated: { 'a' => low }, candidate: { 'a' => low }, offset: [0, 0]).accepted?
  end

  def layer_samples(layers)
    layers.transform_values { |mask| Array.new(2) { |y| Array.new(2) { |x| mask.value_at(x, y) } } }
  end

  def conflict_summary(result)
    result.conflicts.map { |conflict| [conflict.candidate_layer, conflict.accumulated_layer, conflict.pair] }
  end

  def expected_conflict
    FoundryMap::Placement::Conflict.new(candidate_layer: 'a', accumulated_layer: 'b', pair: %w[a b])
  end

  def two_layer_result(pair, occupied_layer, candidate)
    selected_rules = FoundryMap::Placement::ConflictRules.new(layers: %w[a b], disallow_overlap: [pair])
    accumulated = %w[a b].to_h do |layer|
      [layer, layer == occupied_layer ? occupied_mask : FoundryMap::RasterMask.blank(width: 2, height: 2)]
    end
    described_class.new(rules: selected_rules)
                   .evaluate(accumulated:, candidate: { candidate => occupied_mask }, offset: [0, 0])
  end

  it 'reports every conflict in stable pair and orientation order' do
    accumulated = %w[a b c].to_h { |layer| [layer, occupied_mask] }
    candidate = { 'a' => occupied_mask, 'b' => occupied_mask }
    result = evaluator.evaluate(accumulated:, candidate:, offset: [0, 0])

    expected = [['a', 'b', %w[a b]], ['b', 'a', %w[a b]],
                ['b', 'c', %w[b c]], ['a', 'a', %w[a a]]]
    expect([result.accepted?, conflict_summary(result)]).to eq([false, expected])
  end

  it 'records at most one conflict per pair orientation' do
    accumulated = blank_layers
    accumulated['b'] = occupied_mask
    result = evaluator.evaluate(accumulated:, candidate: { 'a' => occupied_mask }, offset: [0, 0])
    expect(result.conflicts.length).to eq(1)
  end

  it 'returns defensive result and pair arrays' do
    result = single_conflict_result
    conflict = result.conflicts.first
    result.conflicts.clear
    conflict.pair.reverse!
    expect([result.conflicts, conflict]).to eq([[expected_conflict], expected_conflict])
  end

  it 'returns value-comparable conflicts' do
    conflict = single_conflict_result.conflicts.first
    same = expected_conflict
    actual = [conflict, conflict.eql?(same), conflict.hash, conflict == Object.new]
    expect(actual).to eq([same, true, same.hash, false])
  end

  it 'does not compare contribution layers within the same candidate' do
    result = evaluator.evaluate(accumulated: blank_layers,
                                candidate: { 'a' => occupied_mask, 'b' => occupied_mask }, offset: [0, 0])
    expect([result.accepted?, result.conflicts]).to eq([true, []])
  end

  [[%w[a b], 'b', 'a'], [%w[a b], 'a', 'b'], [%w[b a], 'b', 'a']].each do |pair, occupied_layer, candidate|
    it "rejects candidate #{candidate} against #{occupied_layer} for pair #{pair.join('/')}" do
      expect(two_layer_result(pair, occupied_layer, candidate)).not_to be_accepted
    end
  end

  it 'supports self-pairs' do
    accumulated = blank_layers
    accumulated['a'] = occupied_mask
    result = evaluator.evaluate(accumulated:, candidate: { 'a' => occupied_mask }, offset: [0, 0])
    expect(result.conflicts.map(&:pair)).to eq([%w[a a]])
  end

  it 'uses the configured inclusive threshold' do
    expect([0.2, 0.3].map { |threshold| threshold_verdict?(threshold) }).to eq([false, true])
  end

  describe '#place!' do
    it 'leaves every accumulated mask unchanged on rejection' do
      accumulated = blank_layers
      accumulated['b'] = raster_mask([[quantum, 0], [0, 0]])
      before = layer_samples(accumulated)
      result = evaluator.place!(accumulated:, candidate: { 'a' => occupied_mask }, offset: [0, 0])
      expect([result.accepted?, layer_samples(accumulated)]).to eq([false, before])
    end

    it 'maximum-composes every supplied layer after complete acceptance' do
      accumulated = blank_layers
      candidate = {
        'a' => raster_mask([[quantum]]),
        'b' => raster_mask([[quantum / 2, quantum]])
      }
      result = evaluator.place!(accumulated:, candidate:, offset: [1, 1])

      actual = [result.accepted?, accumulated['a'].value_at(1, 1),
                accumulated['b'].value_at(1, 1), candidate['a'].value_at(0, 0)]
      expect(actual).to match([true, 1.0, be_within(1.0 / quantum).of(0.5), 1.0])
    end
  end

  describe 'validation' do
    it 'rejects invalid rules at construction' do
      expect { described_class.new(rules: Object.new) }.to raise_error(ArgumentError, /rules/)
    end

    it 'rejects invalid thresholds at construction' do
      [-0.1, 1.1, Float::NAN, Float::INFINITY, Complex(1, 0), '0.5'].each do |threshold|
        expect { described_class.new(rules:, threshold:) }.to raise_error(ArgumentError, /threshold/)
      end
    end

    it 'accepts all accumulated layers independent of hash order' do
      reversed = blank_layers.to_a.reverse.to_h
      expect(evaluator.evaluate(accumulated: reversed, candidate: {}, offset: [0, 0])).to be_accepted
    end

    it 'rejects a missing accumulated layer' do
      expect { evaluator.evaluate(accumulated: blank_layers.except('c'), candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /exactly match/)
    end

    it 'rejects an extra accumulated layer' do
      expect do
        evaluator.evaluate(accumulated: blank_layers.merge('extra' => occupied_mask), candidate: {}, offset: [0, 0])
      end
        .to raise_error(ArgumentError, /exactly match/)
    end

    it 'rejects non-hash accumulated canvases' do
      expect { evaluator.evaluate(accumulated: [], candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /Hash/)
    end

    it 'rejects non-mask accumulated values' do
      expect { evaluator.evaluate(accumulated: blank_layers.merge('a' => Object.new), candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /RasterMask/)
    end

    it 'rejects mismatched accumulated canvases' do
      mismatched = blank_layers.merge('a' => FoundryMap::RasterMask.blank(width: 1, height: 2))
      expect { evaluator.evaluate(accumulated: mismatched, candidate: {}, offset: [0, 0]) }
        .to raise_error(ArgumentError, /identical dimensions/)
    end

    it 'rejects non-hash candidate contributions' do
      expect { evaluator.evaluate(accumulated: blank_layers, candidate: [], offset: [0, 0]) }
        .to raise_error(ArgumentError, /candidate must be a Hash/)
    end

    it 'rejects undeclared candidate contributions' do
      expect { evaluator.evaluate(accumulated: blank_layers, candidate: { 'other' => occupied_mask }, offset: [0, 0]) }
        .to raise_error(ArgumentError, /undeclared/)
    end

    it 'rejects non-mask candidate contributions' do
      expect { evaluator.evaluate(accumulated: blank_layers, candidate: { 'a' => Object.new }, offset: [0, 0]) }
        .to raise_error(ArgumentError, /candidate values/)
    end

    it 'rejects invalid offsets before evaluation or commitment' do
      expect { evaluator.place!(accumulated: blank_layers, candidate: {}, offset: [0.5, 0]) }
        .to raise_error(ArgumentError, /offset/)
    end
  end
end
