# frozen_string_literal: true

require "json"
require_relative "vector"
require_relative "hash_utils"
require_relative "wall_segment/line"

module FoundryMap
  # Represents a single wall line segment
  class WallSegment
    # rubocop:disable Naming/MethodParameterName
    include HashUtils

    DEFAULTS = {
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

    attr_accessor :move, :sight, :sound, :light, :dir, :door, :ds, :threshold, :flags, :id, :c_line

    # Requires coordinates via c: or c_start/c_end. Raises ArgumentError otherwise.
    def initialize(attrs = {})
      src = stringify_keys(attrs || {})
      ensure_coordinates_present!(src)

      # Merge only the non-coordinate defaults
      src_merged = deep_merge(DEFAULTS, src)
      assign_attrs(src_merged)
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

    def self.from_json(json_str)
      parsed = JSON.parse(json_str)
      new(parsed)
    end

    # Foundry-style "c" accessor / writer (array of four ints)
    def c
      @c_line.c
    end

    def c=(arr4)
      @c_line = FoundryMap::WallSegment::Line.new(c: arr4)
    end

    def to_h
      {
        "c" => @c_line.c,
        "move" => @move, "sight" => @sight, "sound" => @sound, "light" => @light,
        "dir" => @dir, "door" => @door, "ds" => @ds, "flags" => @flags, "_id" => @id,
        "threshold" => {
          "light" => @threshold["light"], "sight" => @threshold["sight"], "sound" => @threshold["sound"],
          "attenuation" => @threshold["attenuation"]
        }
      }
    end

    def to_json(*opts)
      to_h.to_json(*opts)
    end

    def fresh_id!
      @id = generate_id
    end

    # Deep copy (including id, hashes, and line)
    def clone
      self.class.new(
        c_start: @c_line.c_start.to_h,
        c_end: @c_line.c_end.to_h,
        move: @move, sight: @sight, sound: @sound, light: @light,
        dir: @dir, door: @door, ds: @ds,
        threshold: deep_dup_hash(@threshold),
        flags: deep_dup_hash(@flags),
        _id: @id
      )
    end

    private

    def ensure_coordinates_present!(src)
      return if src.key?("c") || (src.key?("c_start") && src.key?("c_end"))

      raise ArgumentError, "WallSegment requires c: [x1,y1,x2,y2] or both c_start: and c_end:."
    end

    def assign_attrs(src)
      @id = src["_id"] || generate_id

      # Build the line object from the raw source (stringified keys)
      @c_line = FoundryMap::WallSegment::Line.from_source(src)

      @dir   = src["dir"]
      @door  = src["door"]
      @ds    = src["ds"]
      @flags = src["flags"]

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

    # rubocop:enable Naming/MethodParameterName
  end
end
