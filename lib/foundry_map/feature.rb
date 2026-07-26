# frozen_string_literal: true

require_relative "feature/validation"
require_relative "feature/io"

module FoundryMap
  # A map feature is any kind of object, ground texture, wall etc that can be placed onto a map.
  class Feature
    include Validation
    include IO

    ALLOWED_GRAPHIC_LAYERS  = %i[surface walls top].freeze # Supported rendered layers.
    ALLOWED_CATEGORY_LAYERS = [:difficult].freeze # Supported gameplay-category masks.
    ALLOWED_EXCLUSION_LAYERS = %i[structure spacing].freeze # Supported placement-exclusion masks.

    CATEGORY_SCALE  = 0.1 # Category-mask scale relative to rendered graphics.
    EXCLUSION_SCALE = 0.2 # Exclusion-mask scale relative to rendered graphics.

    # @return [Array<FoundryMap::WallSegment>]
    attr_reader :walls

    # @return [Hash{Symbol => FoundryMap::Graphic}]
    attr_reader :graphics

    # @return [Hash{Symbol => FoundryMap::Graphic}]
    attr_reader :categories

    # @return [Hash{Symbol => FoundryMap::Graphic}]
    attr_reader :exclusion

    # @param walls [Array<FoundryMap::WallSegment>]
    # @param graphics [Hash<Symbol, FoundryMap::Graphic>]
    # @param categories [Hash<Symbol, FoundryMap::Graphic>]
    # @param exclusion [Hash<Symbol, FoundryMap::Graphic>]
    # @return [FoundryMap::Feature]
    def initialize(walls: [], graphics: {}, categories: {}, exclusion: {})
      @walls      = Array(walls)
      @graphics   = (graphics || {}).transform_keys(&:to_sym)
      @categories = (categories || {}).transform_keys(&:to_sym)
      @exclusion  = (exclusion  || {}).transform_keys(&:to_sym)

      validate!
    end

    # Convenience: base (main) graphic dimensions (or nil if none provided)
    # @return [Array(Integer, Integer), nil]
    def base_dimensions
      return nil if @graphics.empty?

      w = first_graphic.image.columns
      h = first_graphic.image.rows
      [w, h]
    end

    # Convenience: category bitmap dimensions (or nil if none provided)
    # @return [Array(Integer, Integer), nil]
    def category_dimensions
      return nil if @categories.empty?

      w = first_category.image.columns
      h = first_category.image.rows
      [w, h]
    end

    # Convenience: exclusion bitmap dimensions (or nil if none provided)
    # @return [Array(Integer, Integer), nil]
    def exclusion_dimensions
      return nil if @exclusion.empty?

      w = first_exclusion.image.columns
      h = first_exclusion.image.rows
      [w, h]
    end

    # @return [FoundryMap::Graphic, nil]
    def first_graphic   = @graphics.values.first

    # @return [FoundryMap::Graphic, nil]
    def first_category  = @categories.values.first

    # @return [FoundryMap::Graphic, nil]
    def first_exclusion = @exclusion.values.first
  end
end
