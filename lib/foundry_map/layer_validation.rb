# frozen_string_literal: true

require_relative 'layer_validation/dimensions'

module FoundryMap
  # Shared validation for rendered, category, exclusion, and wall layers.
  module LayerValidation
    include Dimensions

    # Validate layer names, values, dimensions, scales, greyscale masks, and walls.
    #
    # @return [void]
    def validate!
      validate_walls!
      validate_graphics!
      validate_categories!
      validate_exclusions!
    end

    private

    def validate_graphics!
      validate_graphics_keys!
      validate_graphics_values!
      validate_graphics_dimensions!
    end

    def validate_categories!
      validate_categories_keys!
      validate_categories_values!
      validate_categories_dimensions!
      validate_category_scale!
      validate_categories_greyscale!
    end

    def validate_exclusions!
      validate_exclusion_keys!
      validate_exclusion_values!
      validate_exclusion_dimensions!
      validate_exclusion_scale!
      validate_exclusions_greyscale!
    end

    def validate_walls!
      return if @walls.all?(FoundryMap::WallSegment)

      raise ArgumentError, 'walls must be an Array<FoundryMap::WallSegment>'
    end

    def validate_graphics_keys!
      validate_layer_keys!(@graphics, self.class::ALLOWED_GRAPHIC_LAYERS, 'graphics')
    end

    def validate_categories_keys!
      validate_layer_keys!(@categories, self.class::ALLOWED_CATEGORY_LAYERS, 'categories')
    end

    def validate_exclusion_keys!
      validate_layer_keys!(@exclusion, self.class::ALLOWED_EXCLUSION_LAYERS, 'exclusion')
    end

    def validate_layer_keys!(layers, allowed_layers, label)
      unsupported = layers.keys - allowed_layers
      return if unsupported.empty?

      raise ArgumentError,
            "#{label} contains unsupported layers: #{unsupported.inspect}. Allowed: #{allowed_layers.inspect}"
    end

    def validate_graphics_values!
      validate_layer_values!(@graphics, 'graphics')
    end

    def validate_categories_values!
      validate_layer_values!(@categories, 'categories')
    end

    def validate_exclusion_values!
      validate_layer_values!(@exclusion, 'exclusion')
    end

    def validate_layer_values!(layers, label)
      return if layers.values.all?(FoundryMap::Graphic)

      raise ArgumentError, "#{label} must be a Hash<Symbol, FoundryMap::Graphic>"
    end
  end
end
