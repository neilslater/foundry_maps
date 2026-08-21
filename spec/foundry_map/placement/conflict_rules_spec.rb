# frozen_string_literal: true

RSpec.describe FoundryMap::Placement::ConflictRules do
  subject(:rules) do
    described_class.new(layers: %w[path plants trunks], disallow_overlap: [%w[path trunks], %w[trunks trunks]])
  end

  def mutate_declarations(layers, pairs)
    layers.first.replace('changed')
    pairs.first.reverse!
  end

  it 'retains ordered declarations and answers symmetrically' do
    actual = [rules.layers, rules.disallow_overlap, rules.conflict?('path', 'trunks'),
              rules.conflict?('trunks', 'path'), rules.conflict?('trunks', 'trunks'),
              rules.conflict?('path', 'plants')]
    expect(actual).to eq([%w[path plants trunks], [%w[path trunks], %w[trunks trunks]], true, true, true, false])
  end

  it 'returns defensive declaration arrays' do
    rules.layers << 'other'
    rules.disallow_overlap.first.reverse!
    expect([rules.layers, rules.disallow_overlap.first]).to eq([%w[path plants trunks], %w[path trunks]])
  end

  it 'copies caller declarations' do
    layers = [+'a', +'b']
    pairs = [[+'a', +'b']]
    result = described_class.new(layers:, disallow_overlap: pairs)
    mutate_declarations(layers, pairs)
    expect([result.layers, result.disallow_overlap]).to eq([%w[a b], [%w[a b]]])
  end

  it 'accepts an empty rule list and self-pairs' do
    results = [[], [%w[a a]]].map do |pairs|
      described_class.new(layers: ['a'], disallow_overlap: pairs).conflict?('a', 'a')
    end
    expect(results).to eq([false, true])
  end

  it 'rejects malformed layer declarations' do
    [nil, 'a', [''], ['a', :b]].each do |layers|
      expect { described_class.new(layers:, disallow_overlap: []) }.to raise_error(ArgumentError, /layers/)
    end
  end

  it 'rejects duplicate layer declarations' do
    expect { described_class.new(layers: %w[a a], disallow_overlap: []) }
      .to raise_error(ArgumentError, /duplicates/)
  end

  it 'rejects a non-array conflict declaration' do
    expect { described_class.new(layers: %w[a b], disallow_overlap: nil) }
      .to raise_error(ArgumentError, /disallow_overlap/)
  end

  it 'rejects malformed conflict pairs' do
    [[], ['a'], %w[a b a], ['a', :b]].each do |pair|
      expect { described_class.new(layers: %w[a b], disallow_overlap: [pair]) }
        .to raise_error(ArgumentError, /pairs/)
    end
  end

  it 'rejects undeclared conflict layers' do
    expect { described_class.new(layers: %w[a b], disallow_overlap: [%w[a c]]) }
      .to raise_error(ArgumentError, /undeclared/)
  end

  it 'rejects duplicate unordered pairs' do
    [[%w[a b], %w[b a]], [%w[a a], %w[a a]]].each do |pairs|
      expect { described_class.new(layers: pairs.flatten.uniq, disallow_overlap: pairs) }
        .to raise_error(ArgumentError, /duplicate unordered/)
    end
  end

  it 'rejects queries for undeclared layers' do
    [%w[missing path], %w[path missing]].each do |layers|
      expect { rules.conflict?(*layers) }.to raise_error(ArgumentError, /undeclared/)
    end
  end
end
