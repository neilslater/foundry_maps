# frozen_string_literal: true

require "json"
require_relative "geometry"

module FoundryMap
  # Represents a single wall line segment
  class WallSegment
    # The co-ordinate property "c" is how Foundry does it, keeping it the same here
    # rubocop:disable Naming/MethodParameterName

    include FoundryMap::Geometry

    # Represents a Foundry wall segment with sensible defaults.
    #
    # Keys:
    # - c:          [x1, y1, x2, y2] (Array<Integer>)
    # - move:       Integer
    # - sight:      Integer
    # - sound:      Integer
    # - light:      Integer
    # - dir:        Integer
    # - door:       Integer
    # - ds:         Integer
    # - threshold:  { light:, sight:, sound:, attenuation: } (Hash)
    # - flags:      Hash
    DEFAULTS = {
      "c" => [950, 1450, 950, 1900],
      "move" => 20,
      "sight" => 20,
      "sound" => 20,
      "light" => 20,
      "dir" => 0,
      "door" => 0,
      "ds" => 0,
      "threshold" => {
        "light" => nil,
        "sight" => nil,
        "sound" => nil,
        "attenuation" => false
      },
      "flags" => {}
    }.freeze

    attr_accessor :c, :move, :sight, :sound, :light, :dir, :door, :ds, :threshold, :flags, :id

    # Accepts a Hash with string or symbol keys. Any omitted keys fall back to defaults.
    def initialize(attrs = {})
      src = deep_merge(DEFAULTS, stringify_keys(attrs || {}))
      assign_attrs(src)
    end

    def self.standard(c:)
      new(c:)
    end

    def self.passable_terrain(c:)
      new(c:, move: 0, sight: 10, sound: 10)
    end

    def self.impassable_terrain(c:)
      new(c:, sight: 10, sound: 10)
    end

    # Convenience constructor from a JSON string.
    def self.from_json(json_str)
      parsed = JSON.parse(json_str)
      new(parsed)
    end

    # Ruby Hash (with string keys) shaped exactly like Foundry expects.
    def to_h
      {
        "c" => @c, "move" => @move, "sight" => @sight, "sound" => @sound, "light" => @light,
        "dir" => @dir, "door" => @door, "ds" => @ds, "flags" => @flags, "_id" => @id,
        "threshold" => {
          "light" => @threshold["light"],
          "sight" => @threshold["sight"],
          "sound" => @threshold["sound"],
          "attenuation" => @threshold["attenuation"]
        }
      }
    end

    # JSON string matching the structure shown.
    def to_json(*opts)
      to_h.to_json(*opts)
    end

    def fresh_id!
      @id = generate_id
    end

    private

    def assign_attrs(src)
      @id        = src["_id"] || generate_id

      @c         = src["c"]
      @dir       = src["dir"]
      @door      = src["door"]
      @ds        = src["ds"]
      @flags     = src["flags"]

      assign_blocking_attrs(src)
    end

    def assign_blocking_attrs(src)
      @move      = src["move"]
      @sight     = src["sight"]
      @sound     = src["sound"]
      @light     = src["light"]
      @threshold = src["threshold"]
    end

    def generate_id
      Nanoid.generate(size: 16, alphabet: "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")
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

    # rubocop:enable Naming/MethodParameterName
  end
end
