# frozen_string_literal: true

require_relative "feature/validation"

module FoundryMap
  # A map feature is any kind of object, ground texture, wall etc that can be placed onto a map.
  class Feature
    include Validation

    ALLOWED_GRAPHIC_LAYERS   = %i[surface walls top].freeze
    ALLOWED_CATEGORY_LAYERS  = [:difficult].freeze
    CATEGORY_SCALE           = 0.1

    attr_reader :walls, :graphics, :categories

    # @param walls [Array<FoundryMap::WallSegment>]
    # @param graphics [Hash<Symbol, FoundryMap::Graphic>]
    # @param categories [Hash<Symbol, FoundryMap::Graphic>]
    def initialize(walls: [], graphics: {}, categories: {})
      @walls      = Array(walls)
      @graphics   = (graphics || {}).transform_keys(&:to_sym)
      @categories = (categories || {}).transform_keys(&:to_sym)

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
  end
end
