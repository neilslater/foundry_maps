# frozen_string_literal: true

require_relative "map/validation"
require_relative "map/io"

module FoundryMap
  # A Map aggregates layer graphics plus auxiliary masks used for placement logic.
  # Keep this separate from Feature for now; we may refactor shared logic later.
  class Map
    include Validation
    include IO

    ALLOWED_GRAPHIC_LAYERS   = %i[base surface walls difficult top].freeze # Supported rendered layers.
    ALLOWED_CATEGORY_LAYERS  = [:difficult].freeze # Supported gameplay-category masks.
    ALLOWED_EXCLUSION_LAYERS = %i[structure spacing].freeze # Supported placement-exclusion masks.

    CATEGORY_SCALE  = 0.1 # Category-mask scale relative to rendered graphics.
    EXCLUSION_SCALE = 0.2 # Exclusion-mask scale relative to rendered graphics.

    # @return [Hash{Symbol => FoundryMap::Graphic}, nil] main map layers
    attr_reader :graphic

    # @return [Hash{Symbol => FoundryMap::Graphic}]
    attr_reader :categories

    # @return [Hash{Symbol => FoundryMap::Graphic}]
    attr_reader :exclusion

    # @param walls [Array<FoundryMap::WallSegment>] wall segments associated with the map
    # @param graphics [Hash<Symbol, FoundryMap::Graphic>] main map layers
    # @param categories [Hash<Symbol, FoundryMap::Graphic>] greyscale, 1/10 size of main
    # @param exclusion  [Hash<Symbol, FoundryMap::Graphic>] greyscale, 1/5 size of main
    # @return [FoundryMap::Map]
    def initialize(walls: [], graphics: {}, categories: {}, exclusion: {})
      @walls      = Array(walls)
      @graphics   = (graphics || {}).transform_keys(&:to_sym)
      @categories = (categories || {}).transform_keys(&:to_sym)
      @exclusion  = (exclusion  || {}).transform_keys(&:to_sym)

      validate!
    end

    # Main graphic dimensions (or nil if none provided)
    # @return [Array(Integer, Integer), nil]
    def base_dimensions
      return nil if @graphics.empty?

      w = first_graphic.image.columns
      h = first_graphic.image.rows
      [w, h]
    end

    # Category bitmap dimensions (or nil if none provided)
    # @return [Array(Integer, Integer), nil]
    def category_dimensions
      return nil if @categories.empty?

      w = first_category.image.columns
      h = first_category.image.rows
      [w, h]
    end

    # Exclusion bitmap dimensions (or nil if none provided)
    # @return [Array(Integer, Integer), nil]
    def exclusion_dimensions
      return nil if @exclusion.empty?

      w = first_exclusion.image.columns
      h = first_exclusion.image.rows
      [w, h]
    end

    private

    def first_graphic   = @graphics.values.first
    def first_category  = @categories.values.first
    def first_exclusion = @exclusion.values.first
  end
end
