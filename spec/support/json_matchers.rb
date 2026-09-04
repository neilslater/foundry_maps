# frozen_string_literal: true

require 'json'

# Test-only helpers for semantic JSON comparison and Foundry opaque ID traversal.
module JsonMatcherSupport
  module_function

  # Decode JSON text or recursively duplicate an already decoded JSON value,
  # removing exact +_id+ object keys.
  # @param value [String, Hash, Array, Numeric, Boolean, nil] JSON text or value
  # @return [Object] independently owned normalized JSON value
  def normalize_structure(value)
    remove_foundry_ids(decode_or_duplicate(value))
  end

  # Decode JSON text or recursively duplicate an already decoded JSON value.
  # @param value [String, Hash, Array, Numeric, Boolean, nil] JSON text or value
  # @return [Object] independently owned JSON value
  def decode_or_duplicate(value)
    decoded = value.is_a?(String) ? decode_string(value) : value
    duplicate_json_value(decoded)
  end

  # Collect every exact +_id+ value, or treat a top-level scalar array as an
  # explicitly supplied ID collection so malformed entries remain visible.
  # @param value [String, Hash, Array] JSON text, decoded document, or ID list
  # @return [Array<Object>] independently owned ID values
  def foundry_ids(value)
    decoded = decode_or_duplicate(value)
    explicit_collection = decoded.is_a?(Array) && decoded.none? { |entry| entry.is_a?(Hash) || entry.is_a?(Array) }
    return decoded if explicit_collection

    collect_foundry_ids(decoded)
  end

  def duplicate_json_value(value)
    case value
    when Hash then duplicate_json_hash(value)
    when Array then value.map { |nested| duplicate_json_value(nested) }
    when String then value.dup
    when Numeric, TrueClass, FalseClass, NilClass then value
    else raise ArgumentError, "unsupported decoded JSON value: #{value.class}"
    end
  end
  private_class_method :duplicate_json_value

  def duplicate_json_hash(value)
    value.each_with_object({}) do |(key, nested), copy|
      raise ArgumentError, 'decoded JSON object keys must be Strings' unless key.is_a?(String)

      copy[key.dup] = duplicate_json_value(nested)
    end
  end
  private_class_method :duplicate_json_hash

  def decode_string(value)
    JSON.parse(value)
  rescue JSON::ParserError
    value
  end
  private_class_method :decode_string

  def remove_foundry_ids(value)
    case value
    when Hash
      value.each_with_object({}) do |(key, nested), copy|
        copy[key.dup] = remove_foundry_ids(nested) unless key == '_id'
      end
    when Array then value.map { |nested| remove_foundry_ids(nested) }
    when String then value.dup
    else value
    end
  end
  private_class_method :remove_foundry_ids

  def collect_foundry_ids(value, result = [])
    case value
    when Hash then collect_hash_ids(value, result)
    when Array then value.each { |nested| collect_foundry_ids(nested, result) }
    end
    result
  end
  private_class_method :collect_foundry_ids

  def collect_hash_ids(value, result)
    value.each do |key, nested|
      if key == '_id'
        result << (nested.is_a?(String) ? nested.dup : nested)
      else
        collect_foundry_ids(nested, result)
      end
    end
  end
  private_class_method :collect_hash_ids
end

RSpec::Matchers.define :be_json_equivalent_to do |expected|
  match do |actual|
    @actual_normalized = JsonMatcherSupport.normalize_structure(actual)
    @expected_normalized = JsonMatcherSupport.normalize_structure(expected)
    @actual_normalized == @expected_normalized
  end

  failure_message do
    "expected semantic JSON equivalence after exact _id removal\n" \
      "expected: #{JSON.pretty_generate(@expected_normalized)}\n" \
      "actual:   #{JSON.pretty_generate(@actual_normalized)}"
  end

  failure_message_when_negated do
    'expected semantic JSON values to differ after exact _id removal'
  end
end

RSpec::Matchers.define :have_valid_unique_foundry_ids do
  match do |actual|
    @ids = JsonMatcherSupport.foundry_ids(actual)
    @malformed = @ids.reject { |id| id.is_a?(String) && /\A[A-Za-z0-9]{16}\z/.match?(id) }
    @duplicates = @ids.tally.select { |_id, count| count > 1 }.keys
    @malformed.empty? && @duplicates.empty?
  end

  failure_message do
    details = []
    details << "malformed IDs: #{@malformed.inspect}" unless @malformed.empty?
    details << "duplicate IDs: #{@duplicates.inspect}" unless @duplicates.empty?
    "expected all exact _id values to be unique 16-character ASCII alphanumeric strings; #{details.join('; ')}"
  end
end
