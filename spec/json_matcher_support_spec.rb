# frozen_string_literal: true

RSpec.describe JsonMatcherSupport do
  describe JsonMatcherSupport do
    it 'recursively duplicates and removes only exact _id keys' do
      source = {
        '_id' => 'AAAAAAAAAAAAAAAA',
        'identity' => 'kept',
        'nested' => [{ '_id' => 'BBBBBBBBBBBBBBBB', 'document_id' => +'kept-too' }]
      }
      normalized = described_class.normalize_structure(source)
      source['nested'].first['document_id'].replace('changed')

      expect([normalized, source.key?('_id')])
        .to eq([{ 'identity' => 'kept', 'nested' => [{ 'document_id' => 'kept-too' }] }, true])
    end

    it 'supports top-level decoded string and scalar values' do
      values = ['plain string', '"encoded string"', 12, true, nil]
      expect(values.map { |value| described_class.normalize_structure(value) })
        .to eq(['plain string', 'encoded string', 12, true, nil])
    end

    [{ symbol: true }, Object.new].each do |value|
      it "rejects unsupported decoded value #{value.inspect}" do
        expect { described_class.normalize_structure(value) }.to raise_error(ArgumentError)
      end
    end
  end

  describe 'be_json_equivalent_to' do
    it 'ignores object key order, whitespace, escape spelling, and nested IDs' do
      actual = <<~JSON
        { "label": "A", "nested": { "_id": "AAAAAAAAAAAAAAAA", "escaped": "\\u0062" }, "items": [1, 2] }
      JSON
      expected = { 'items' => [1, 2], 'nested' => { '_id' => 'BBBBBBBBBBBBBBBB', 'escaped' => 'b' }, 'label' => 'A' }
      expect(actual).to be_json_equivalent_to(expected)
    end

    it 'preserves decoded strings, similarly named ID fields, and array order' do
      pairs = [[{ 'label' => 'A' }, { 'label' => 'B' }],
               [{ 'document_id' => 'A' }, { 'document_id' => 'B' }],
               [{ 'items' => [1, 2] }, { 'items' => [2, 1] }]]
      expect(pairs.map { |actual, expected| be_json_equivalent_to(expected).matches?(actual) }).to all(be(false))
    end

    it 'does not mutate decoded caller structures' do
      actual = { '_id' => 'AAAAAAAAAAAAAAAA', 'items' => ['a'] }
      expected = { '_id' => 'BBBBBBBBBBBBBBBB', 'items' => ['a'] }
      copies = [actual, expected].map { |value| Marshal.load(Marshal.dump(value)) }
      result = be_json_equivalent_to(expected).matches?(actual)
      expect([result, actual, expected]).to eq([true, *copies])
    end

    it 'provides useful positive and negative failure messages' do
      matcher = be_json_equivalent_to({ 'a' => 2 })
      matching = be_json_equivalent_to({ 'a' => 1 })
      results = [matcher.matches?({ 'a' => 1 }), matcher.failure_message,
                 matching.matches?({ 'a' => 1 }), matching.failure_message_when_negated]
      expect(results).to match([false, include('expected:', 'actual:'), true, include('to differ')])
    end
  end

  describe 'have_valid_unique_foundry_ids' do
    it 'validates nested exact IDs and explicit ID collections' do
      document = {
        '_id' => 'AbCdEf0123456789',
        'children' => [{ '_id' => 'zYxWvU9876543210' }],
        'not_id' => 'malformed-is-ignored'
      }
      values = [document, %w[AbCdEf0123456789 zYxWvU9876543210], { 'no_ids' => true }]
      expect(values.map { |value| have_valid_unique_foundry_ids.matches?(value) }).to all(be(true))
    end

    it 'detects malformed string and non-string IDs' do
      matcher = have_valid_unique_foundry_ids
      result = matcher.matches?({ 'a' => { '_id' => 'short' }, 'b' => { '_id' => 12 } })
      explicit_result = have_valid_unique_foundry_ids.matches?(['AbCdEf0123456789', 12])
      expect([result, matcher.failure_message, explicit_result]).to match([false, include('malformed IDs'), false])
    end

    it 'detects duplicate IDs across a document or explicit collection' do
      duplicate = 'AbCdEf0123456789'
      matcher = have_valid_unique_foundry_ids
      result = matcher.matches?({ '_id' => duplicate, 'nested' => [{ '_id' => duplicate }] })
      explicit_result = have_valid_unique_foundry_ids.matches?([duplicate, duplicate])
      expect([result, matcher.failure_message, explicit_result]).to match([false, include('duplicate IDs'), false])
    end

    it 'accepts JSON text without mutating decoded inputs' do
      source = { '_id' => 'AbCdEf0123456789' }
      copy = source.dup
      results = [have_valid_unique_foundry_ids.matches?(JSON.generate(source)),
                 have_valid_unique_foundry_ids.matches?(source), source]
      expect(results).to eq([true, true, copy])
    end
  end
end
