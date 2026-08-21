# frozen_string_literal: true

module FoundryMap
  module LayerValidation
    # Dimension, scale, and greyscale checks shared by map-like layer owners.
    module Dimensions
      private

      def validate_graphics_dimensions!
        validate_layer_dimensions!(@graphics, first_graphic, 'graphic')
      end

      def validate_categories_dimensions!
        validate_layer_dimensions!(@categories, first_category, 'category')
      end

      def validate_exclusion_dimensions!
        validate_layer_dimensions!(@exclusion, first_exclusion, 'exclusion')
      end

      def validate_layer_dimensions!(layers, first_layer, label)
        return if layers.empty?

        expected_width = first_layer.image.columns
        expected_height = first_layer.image.rows
        layers.each do |layer, graphic|
          validate_layer_dimension!(graphic, layer, label, expected_width, expected_height)
        end
      end

      def validate_layer_dimension!(graphic, layer, label, expected_width, expected_height)
        width = graphic.image.columns
        height = graphic.image.rows
        return if width == expected_width && height == expected_height

        raise ArgumentError,
              "#{label} layer #{layer.inspect} has size #{width}x#{height}, " \
              "expected #{expected_width}x#{expected_height}"
      end

      def validate_category_scale!
        return if @graphics.empty? || @categories.empty?

        graphics_width, graphics_height = base_dimensions
        category_width, category_height = category_dimensions
        unless (graphics_width % 10).zero? && (graphics_height % 10).zero?
          raise ArgumentError,
                "graphics dimensions must be divisible by 10 (got #{graphics_width}x#{graphics_height})"
        end

        validate_category_size_relationship!(graphics_width, graphics_height, category_width, category_height)
      end

      def validate_exclusion_scale!
        return if @graphics.empty? || @exclusion.empty?

        graphics_width, graphics_height = base_dimensions
        exclusion_width, exclusion_height = exclusion_dimensions
        unless (graphics_width % 5).zero? && (graphics_height % 5).zero?
          raise ArgumentError,
                "graphics dimensions must be divisible by 5 (got #{graphics_width}x#{graphics_height})"
        end

        validate_exclusion_size_relationship!(graphics_width, graphics_height, exclusion_width, exclusion_height)
      end

      def validate_category_size_relationship!(graphics_width, graphics_height, category_width, category_height)
        expected_width = (graphics_width * self.class::CATEGORY_SCALE).to_i
        expected_height = (graphics_height * self.class::CATEGORY_SCALE).to_i
        return if category_width == expected_width && category_height == expected_height

        raise ArgumentError,
              "category dimensions #{category_width}x#{category_height} " \
              "(expected #{expected_width}x#{expected_height})"
      end

      def validate_exclusion_size_relationship!(graphics_width, graphics_height, exclusion_width, exclusion_height)
        expected_width = (graphics_width * self.class::EXCLUSION_SCALE).to_i
        expected_height = (graphics_height * self.class::EXCLUSION_SCALE).to_i
        return if exclusion_width == expected_width && exclusion_height == expected_height

        raise ArgumentError,
              "exclusion dimensions #{exclusion_width}x#{exclusion_height} " \
              "(expected #{expected_width}x#{expected_height})"
      end

      def validate_categories_greyscale!
        validate_layers_greyscale!(@categories, 'category')
      end

      def validate_exclusions_greyscale!
        validate_layers_greyscale!(@exclusion, 'exclusion')
      end

      def validate_layers_greyscale!(layers, label)
        layers.each do |layer, graphic|
          next if graphic.image.colorspace == Magick::GRAYColorspace

          raise ArgumentError, "#{label} layer #{layer.inspect} must be greyscale (GRAYColorspace)"
        end
      end
    end
  end
end
