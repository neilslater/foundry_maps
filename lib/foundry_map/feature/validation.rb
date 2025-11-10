# frozen_string_literal: true

module FoundryMap
  class Feature
    # Validation routines for FoundryMap::Feature
    module Validation
      def validate!
        validate_walls!
        validate_graphics_keys!
        validate_categories_keys!

        validate_graphics_values!
        validate_categories_values!

        validate_graphics_dimensions!
        validate_categories_dimensions!
        validate_category_scale!
        validate_categories_greyscale!
      end

      private

      def validate_walls!
        return if @walls.all? { |w| w.is_a?(FoundryMap::WallSegment) }

        raise ArgumentError, "walls must be an Array<FoundryMap::WallSegment>"
      end

      def validate_graphics_keys!
        bad = @graphics.keys - ALLOWED_GRAPHIC_LAYERS
        return if bad.empty?

        raise ArgumentError,
              "graphics contains unsupported layers: #{bad.inspect}. Allowed: #{ALLOWED_GRAPHIC_LAYERS.inspect}"
      end

      def validate_categories_keys!
        bad = @categories.keys - ALLOWED_CATEGORY_LAYERS
        return if bad.empty?

        raise ArgumentError,
              "categories contains unsupported layers: #{bad.inspect}. Allowed: #{ALLOWED_CATEGORY_LAYERS.inspect}"
      end

      def validate_graphics_values!
        return if @graphics.values.all? { |g| g.is_a?(FoundryMap::Graphic) }

        raise ArgumentError, "graphics must be a Hash<Symbol, FoundryMap::Graphic>"
      end

      def validate_categories_values!
        return if @categories.values.all? { |g| g.is_a?(FoundryMap::Graphic) }

        raise ArgumentError, "categories must be a Hash<Symbol, FoundryMap::Graphic>"
      end

      def validate_graphics_dimensions!
        return if @graphics.empty?

        w0 = first_graphic.image.columns
        h0 = first_graphic.image.rows
        @graphics.each do |layer, g|
          w = g.image.columns
          h = g.image.rows
          next if w == w0 && h == h0

          raise ArgumentError, "graphic layer #{layer.inspect} has size #{w}x#{h}, expected #{w0}x#{h0}"
        end
      end

      def validate_categories_dimensions!
        return if @categories.empty?

        w0 = first_category.image.columns
        h0 = first_category.image.rows
        @categories.each do |layer, g|
          w = g.image.columns
          h = g.image.rows
          next if w == w0 && h == h0

          raise ArgumentError, "category layer #{layer.inspect} has size #{w}x#{h}, expected #{w0}x#{h0}"
        end
      end

      def validate_category_scale!
        return if @graphics.empty? || @categories.empty?

        gw, gh = base_dimensions
        cw, ch = category_dimensions

        unless (gw % 10).zero? && (gh % 10).zero?
          raise ArgumentError, "graphics dimensions must be divisible by 10 (got #{gw}x#{gh})"
        end

        validate_category_size_relationship!(gw, gh, cw, ch)
      end

      # rubocop:disable Naming/MethodParameterName
      def validate_category_size_relationship!(gw, gh, cw, ch)
        expected_w = (gw * CATEGORY_SCALE).to_i
        expected_h = (gh * CATEGORY_SCALE).to_i

        return if cw == expected_w && ch == expected_h

        raise ArgumentError, "category dimensions #{cw}x#{ch} (expected #{expected_w}x#{expected_h})"
      end
      # rubocop:enable Naming/MethodParameterName

      def validate_categories_greyscale!
        return if @categories.empty?

        @categories.each do |layer, g|
          next if g.image.colorspace == Magick::GRAYColorspace

          raise ArgumentError, "category layer #{layer.inspect} must be greyscale (GRAYColorspace)"
        end
      end

      def first_graphic
        @graphics.values.first
      end

      def first_category
        @categories.values.first
      end
    end
  end
end
