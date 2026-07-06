# frozen_string_literal: true

module FoundryMap
  class Feature
    # Validation routines for FoundryMap::Feature
    module Validation # rubocop:disable Metrics/ModuleLength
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

      def validate_exclusion_keys!
        bad = @exclusion.keys - ALLOWED_EXCLUSION_LAYERS
        return if bad.empty?

        raise ArgumentError,
              "exclusion contains unsupported layers: #{bad.inspect}. Allowed: #{ALLOWED_EXCLUSION_LAYERS.inspect}"
      end

      def validate_graphics_values!
        return if @graphics.values.all?(FoundryMap::Graphic)

        raise ArgumentError, "graphics must be a Hash<Symbol, FoundryMap::Graphic>"
      end

      def validate_categories_values!
        return if @categories.values.all?(FoundryMap::Graphic)

        raise ArgumentError, "categories must be a Hash<Symbol, FoundryMap::Graphic>"
      end

      def validate_exclusion_values!
        return if @exclusion.values.all?(FoundryMap::Graphic)

        raise ArgumentError, "exclusion must be a Hash<Symbol, FoundryMap::Graphic>"
      end

      def validate_graphics_dimensions!
        return if @graphics.empty?

        w0 = first_graphic.image.columns
        h0 = first_graphic.image.rows
        @graphics.each do |layer, graphic|
          w = graphic.image.columns
          h = graphic.image.rows
          next if w == w0 && h == h0

          raise ArgumentError, "graphic layer #{layer.inspect} has size #{w}x#{h}, expected #{w0}x#{h0}"
        end
      end

      def validate_categories_dimensions!
        return if @categories.empty?

        w0 = first_category.image.columns
        h0 = first_category.image.rows
        @categories.each do |layer, graphic|
          w = graphic.image.columns
          h = graphic.image.rows
          next if w == w0 && h == h0

          raise ArgumentError, "category layer #{layer.inspect} has size #{w}x#{h}, expected #{w0}x#{h0}"
        end
      end

      def validate_exclusion_dimensions!
        return if @exclusion.empty?

        w0 = first_exclusion.image.columns
        h0 = first_exclusion.image.rows
        @exclusion.each do |layer, graphic|
          w = graphic.image.columns
          h = graphic.image.rows
          next if w == w0 && h == h0

          raise ArgumentError, "exclusion layer #{layer.inspect} has size #{w}x#{h}, expected #{w0}x#{h0}"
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

      def validate_exclusion_scale!
        return if @graphics.empty? || @exclusion.empty?

        gw, gh = base_dimensions
        ew, eh = exclusion_dimensions

        unless (gw % 5).zero? && (gh % 5).zero?
          raise ArgumentError, "graphics dimensions must be divisible by 5 (got #{gw}x#{gh})"
        end

        validate_exclusion_size_relationship!(gw, gh, ew, eh)
      end

      # rubocop:disable Naming/MethodParameterName
      def validate_category_size_relationship!(gw, gh, cw, ch)
        expected_w = (gw * CATEGORY_SCALE).to_i
        expected_h = (gh * CATEGORY_SCALE).to_i
        return if cw == expected_w && ch == expected_h

        raise ArgumentError, "category dimensions #{cw}x#{ch} (expected #{expected_w}x#{expected_h})"
      end

      def validate_exclusion_size_relationship!(gw, gh, ew, eh)
        expected_w = (gw * EXCLUSION_SCALE).to_i
        expected_h = (gh * EXCLUSION_SCALE).to_i
        return if ew == expected_w && eh == expected_h

        raise ArgumentError, "exclusion dimensions #{ew}x#{eh} (expected #{expected_w}x#{expected_h})"
      end
      # rubocop:enable Naming/MethodParameterName

      def validate_categories_greyscale!
        return if @categories.empty?

        @categories.each do |layer, graphic|
          next if graphic.image.colorspace == Magick::GRAYColorspace

          raise ArgumentError, "category layer #{layer.inspect} must be greyscale (GRAYColorspace)"
        end
      end

      def validate_exclusions_greyscale!
        return if @exclusion.empty?

        @exclusion.each do |layer, graphic|
          next if graphic.image.colorspace == Magick::GRAYColorspace

          raise ArgumentError, "exclusion layer #{layer.inspect} must be greyscale (GRAYColorspace)"
        end
      end
    end
  end
end
