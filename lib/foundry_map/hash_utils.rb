# frozen_string_literal: true

require "json"
require_relative "vector"
require_relative "wall_segment/line"

module FoundryMap
  # Adds helpers for deep cloning and deep merging
  module HashUtils
    private

    def deep_dup_hash(hash)
      Marshal.load(Marshal.dump(hash))
    end

    def stringify_keys(hash)
      hash.each_with_object({}) do |(k, v), h|
        key = k.to_s
        h[key] =
          case v
          when Hash  then stringify_keys(v)
          when Array then v.map { |el| el.is_a?(Hash) ? stringify_keys(el) : el }
          else v
          end
      end
    end

    def deep_merge(base, extra)
      merged = Marshal.load(Marshal.dump(base)) # deep dup
      deep_merge_into!(merged, extra)
    end

    def deep_merge_into!(target, src)
      src.each do |k, v|
        if v.is_a?(Hash) && target[k].is_a?(Hash)
          deep_merge_into!(target[k], v)
        else
          target[k] = v
        end
      end
      target
    end
  end
end
