# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Strict checks shared by the two experimental input documents.
    module Validation
      # Parse a document and qualify errors with the input filename.
      def read_document(path)
        yield JSON.parse(File.binread(path))
      rescue ArgumentError, JSON::ParserError, SystemCallError => e
        raise ArgumentError, "#{path} — #{e.message}"
      end

      private

      def fields(object, required, optional = [])
        raise ArgumentError, "expected object with #{required.join(', ')}" unless object.is_a?(Hash)

        required.each { |key| raise ArgumentError, "missing #{key}" unless object.key?(key) }
        extra = object.keys - required - optional
        raise ArgumentError, "unknown keys #{extra.join(', ')}" unless extra.empty?
      end

      def text(value, label)
        return value if value.is_a?(String) && !value.strip.empty?

        raise ArgumentError, "expected non-empty #{label}"
      end

      def number(value, label, range)
        return value if value.is_a?(Numeric) && value.to_f.finite? && range.cover?(value)

        raise ArgumentError, "#{label} must be a finite number in #{range}"
      end

      def ids(items, label)
        raise ArgumentError, "expected array of #{label}" unless items.is_a?(Array)

        names = items.map { |item| identifier(item, label) }
        raise ArgumentError, "duplicate #{label} id" unless names.uniq == names

        names
      end

      def identifier(item, label)
        name = item['id'] if item.is_a?(Hash)
        return name if name.is_a?(String) && /\A[a-z0-9][a-z0-9._-]*\z/.match?(name)

        raise ArgumentError, "invalid #{label} id"
      end
    end
  end
end
