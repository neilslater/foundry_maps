# frozen_string_literal: true

require 'json'
require_relative 'wall_segment/line'

module FoundryMap
  # Represents a single wall line segment
  class WallSegment
    include HashUtils

    # Foundry VTT wall defaults applied before caller-provided attributes.
    DEFAULTS = {
      'move' => 20,
      'sight' => 20,
      'sound' => 20,
      'light' => 20,
      'dir' => 0,
      'door' => 0,
      'ds' => 0,
      'threshold' => {
        'light' => nil,
        'sight' => nil,
        'sound' => nil,
        'attenuation' => false
      },
      'flags' => {}
    }.freeze

    # @!attribute [rw] move
    #   @return [Integer] movement blocking mode
    # @!attribute [rw] sight
    #   @return [Integer] sight blocking mode
    # @!attribute [rw] sound
    #   @return [Integer] sound blocking mode
    # @!attribute [rw] light
    #   @return [Integer] light blocking mode
    # @!attribute [rw] dir
    #   @return [Integer] wall direction mode
    # @!attribute [rw] door
    #   @return [Integer] door mode
    # @!attribute [rw] ds
    #   @return [Integer] door state
    # @!attribute [rw] threshold
    #   @return [Hash] threshold settings
    # @!attribute [rw] flags
    #   @return [Hash] Foundry flags
    # @!attribute [rw] id
    #   @return [String] Foundry wall id
    # @!attribute [rw] c_line
    #   @return [FoundryMap::WallSegment::Line] coordinate line
    attr_accessor :move, :sight, :sound, :light, :dir, :door, :ds, :threshold, :flags, :id, :c_line

    # Requires coordinates via c: or c_start/c_end. Raises ArgumentError otherwise.
    #
    # @param attrs [Hash] Foundry wall attributes plus c or c_start/c_end coordinates
    # @return [FoundryMap::WallSegment]
    def initialize(attrs = {})
      src = stringify_keys(attrs || {})
      ensure_coordinates_present!(src)

      # Merge only the non-coordinate defaults
      src_merged = deep_merge(DEFAULTS, src)
      assign_attrs(src_merged)
    end

    # Build a standard blocking wall segment.
    #
    # @param coordinates [Hash] keyword hash containing Foundry-style +c+ coordinates
    # @return [FoundryMap::WallSegment]
    def self.standard(**coordinates)
      new(c: extract_coordinate!(coordinates))
    end

    # Build a terrain wall that blocks neither movement nor line of sight fully.
    #
    # @param coordinates [Hash] keyword hash containing Foundry-style +c+ coordinates
    # @return [FoundryMap::WallSegment]
    def self.passable_terrain(**coordinates)
      new(c: extract_coordinate!(coordinates), move: 0, sight: 10, sound: 10)
    end

    # Build a terrain wall that blocks movement while partially affecting sight and sound.
    #
    # @param coordinates [Hash] keyword hash containing Foundry-style +c+ coordinates
    # @return [FoundryMap::WallSegment]
    def self.impassable_terrain(**coordinates)
      new(c: extract_coordinate!(coordinates), sight: 10, sound: 10)
    end

    # Build a wall segment from a JSON object string.
    #
    # @param json_str [String] JSON representation of a Foundry wall segment
    # @return [FoundryMap::WallSegment]
    def self.from_json(json_str)
      parsed = JSON.parse(json_str)
      new(parsed)
    end

    # Foundry-style "c" accessor / writer (array of four ints)
    #
    # @return [Array(Integer, Integer, Integer, Integer)]
    def c
      @c_line.c
    end

    # Replace the wall coordinates from a Foundry-style coordinate array.
    #
    # @param arr4 [Array(Numeric, Numeric, Numeric, Numeric)] Foundry-style coordinate array
    # @return [FoundryMap::WallSegment::Line]
    def c=(arr4)
      @c_line = FoundryMap::WallSegment::Line.new(c: arr4)
    end

    # Convert this wall segment to a Foundry-compatible hash.
    #
    # @return [Hash]
    def to_h
      {
        'c' => @c_line.c,
        'move' => @move, 'sight' => @sight, 'sound' => @sound, 'light' => @light,
        'dir' => @dir, 'door' => @door, 'ds' => @ds, 'flags' => @flags, '_id' => @id,
        'threshold' => {
          'light' => @threshold['light'], 'sight' => @threshold['sight'], 'sound' => @threshold['sound'],
          'attenuation' => @threshold['attenuation']
        }
      }
    end

    # Convert this wall segment to JSON.
    #
    # @param opts [Array<Object>] options forwarded to Hash#to_json
    # @return [String]
    def to_json(*opts)
      to_h.to_json(*opts)
    end

    # Replace this segment's id with a newly generated Nanoid.
    #
    # @return [String] new id
    def fresh_id!
      @id = generate_id
    end

    # Deep copy (including id, hashes, and line)
    #
    # @return [FoundryMap::WallSegment]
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
      return if src.key?('c') || (src.key?('c_start') && src.key?('c_end'))

      raise ArgumentError, 'WallSegment requires c: [x1,y1,x2,y2] or both c_start: and c_end:.'
    end

    def assign_attrs(src)
      @id = src['_id'] || generate_id

      # Build the line object from the raw source (stringified keys)
      @c_line = FoundryMap::WallSegment::Line.from_source(src)

      @dir   = src['dir']
      @door  = src['door']
      @ds    = src['ds']
      @flags = src['flags']

      assign_blocking_attrs(src)
    end

    def assign_blocking_attrs(src)
      @move      = src['move']
      @sight     = src['sight']
      @sound     = src['sound']
      @light     = src['light']
      @threshold = src['threshold']
    end

    def generate_id
      Nanoid.generate(size: 16, alphabet: '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ')
    end

    def self.extract_coordinate!(coordinates)
      unexpected = coordinates.keys - [:c]
      raise ArgumentError, "unknown keyword: #{unexpected.first.inspect}" unless unexpected.empty?

      coordinates.fetch(:c) { raise ArgumentError, 'missing keyword: :c' }
    end
    private_class_method :extract_coordinate!
  end
end
