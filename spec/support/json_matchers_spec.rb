# frozen_string_literal: true

RSpec.describe "semantic JSON matchers" do
  describe JsonMatcherSupport do
    it "recursively duplicates and removes only exact _id keys" do
      source = {
        "_id" => "AAAAAAAAAAAAAAAA",
        "identity" => "kept",
        "nested" => [{ "_id" => "BBBBBBBBBBBBBBBB", "document_id" => +"kept-too" }]
      }
      normalized = described_class.normalize_structure(source)
      source["nested"].first["document_id"].replace("changed")

      expect(normalized).to eq({ "identity" => "kept", "nested" => [{ "document_id" => "kept-too" }] })
      expect(source).to have_key("_id")
    end

    it "supports top-level decoded string and scalar values" do
      expect(described_class.normalize_structure("plain string")).to eq("plain string")
      expect(described_class.normalize_structure('"encoded string"')).to eq("encoded string")
      expect(described_class.normalize_structure(12)).to eq(12)
      expect(described_class.normalize_structure(true)).to be(true)
      expect(described_class.normalize_structure(nil)).to be_nil
    end

    it "rejects non-string object keys and unsupported decoded values" do
      expect { described_class.normalize_structure({ symbol: true }) }.to raise_error(ArgumentError, /keys/)
      expect { described_class.normalize_structure(Object.new) }.to raise_error(ArgumentError, /unsupported/)
    end
  end

  describe "be_json_equivalent_to" do
    it "ignores object key order, whitespace, escape spelling, and nested IDs" do
      actual = <<~JSON
        { "label": "A", "nested": { "_id": "AAAAAAAAAAAAAAAA", "escaped": "\\u0062" }, "items": [1, 2] }
      JSON
      expected = { "items" => [1, 2], "nested" => { "_id" => "BBBBBBBBBBBBBBBB", "escaped" => "b" }, "label" => "A" }
      expect(actual).to be_json_equivalent_to(expected)
    end

    it "preserves decoded strings, similarly named ID fields, and array order" do
      expect({ "label" => "A" }).not_to be_json_equivalent_to({ "label" => "B" })
      expect({ "document_id" => "A" }).not_to be_json_equivalent_to({ "document_id" => "B" })
      expect({ "items" => [1, 2] }).not_to be_json_equivalent_to({ "items" => [2, 1] })
    end

    it "does not mutate decoded caller structures" do
      actual = { "_id" => "AAAAAAAAAAAAAAAA", "items" => ["a"] }
      expected = { "_id" => "BBBBBBBBBBBBBBBB", "items" => ["a"] }
      actual_copy = Marshal.load(Marshal.dump(actual))
      expected_copy = Marshal.load(Marshal.dump(expected))
      expect(actual).to be_json_equivalent_to(expected)
      expect(actual).to eq(actual_copy)
      expect(expected).to eq(expected_copy)
    end

    it "provides useful positive and negative failure messages" do
      matcher = be_json_equivalent_to({ "a" => 2 })
      expect(matcher.matches?({ "a" => 1 })).to be(false)
      expect(matcher.failure_message).to include("expected:", "actual:")
      matching = be_json_equivalent_to({ "a" => 1 })
      expect(matching.matches?({ "a" => 1 })).to be(true)
      expect(matching.failure_message_when_negated).to include("to differ")
    end
  end

  describe "have_valid_unique_foundry_ids" do
    it "validates nested exact IDs and explicit ID collections" do
      document = {
        "_id" => "AbCdEf0123456789",
        "children" => [{ "_id" => "zYxWvU9876543210" }],
        "not_id" => "malformed-is-ignored"
      }
      expect(document).to have_valid_unique_foundry_ids
      expect(%w[AbCdEf0123456789 zYxWvU9876543210]).to have_valid_unique_foundry_ids
      expect({ "no_ids" => true }).to have_valid_unique_foundry_ids
    end

    it "detects malformed string and non-string IDs" do
      matcher = have_valid_unique_foundry_ids
      expect(matcher.matches?({ "a" => { "_id" => "short" }, "b" => { "_id" => 12 } })).to be(false)
      expect(matcher.failure_message).to include("malformed IDs")
      expect(["AbCdEf0123456789", 12]).not_to have_valid_unique_foundry_ids
    end

    it "detects duplicate IDs across a document or explicit collection" do
      duplicate = "AbCdEf0123456789"
      matcher = have_valid_unique_foundry_ids
      expect(matcher.matches?({ "_id" => duplicate, "nested" => [{ "_id" => duplicate }] })).to be(false)
      expect(matcher.failure_message).to include("duplicate IDs")
      expect([duplicate, duplicate]).not_to have_valid_unique_foundry_ids
    end

    it "accepts JSON text without mutating decoded inputs" do
      source = { "_id" => "AbCdEf0123456789" }
      copy = source.dup
      expect(JSON.generate(source)).to have_valid_unique_foundry_ids
      expect(source).to have_valid_unique_foundry_ids
      expect(source).to eq(copy)
    end
  end
end
