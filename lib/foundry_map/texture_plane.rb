# frozen_string_literal: true

module FoundryMap
  # A coordinate-stable infinite plane made by repeating one texture tile.
  class TexturePlane
    # @param tile [String, Magick::Image, Magick::ImageList, FoundryMap::Graphic] seamless texture tile
    # @param origin [FoundryMap::Vector, Array(Numeric, Numeric), Hash] top-left corner of tile (0, 0)
    def initialize(tile:, origin: Vector.zero)
      @tile = coerce_tile(tile)
      @origin = coerce_origin(origin)
    end

    # Render an exact rectangular window from the repeated texture plane.
    #
    # @param width [Integer] positive output width in pixels
    # @param height [Integer] positive output height in pixels
    # @param coordinates [Hash] required integer x and y edges in plane coordinates
    # @return [FoundryMap::Graphic]
    def window(width:, height:, **coordinates)
      horizontal_coordinate, vertical_coordinate = window_coordinates(coordinates)
      validate_dimension(width, :width)
      validate_dimension(height, :height)

      shifted_tile = phase_shifted_tile(horizontal_coordinate, vertical_coordinate)
      canvas = transparent_canvas(width, height)
      canvas.composite_tiled!(shifted_tile, Magick::SrcCompositeOp)
      Graphic.new(canvas, clone: false)
    ensure
      shifted_tile&.destroy!
    end

    private

    attr_reader :tile, :origin

    def coerce_tile(value)
      raise ArgumentError, 'tile must contain an image' if value.is_a?(Magick::ImageList) && value.empty?

      Graphic.new(value)
    end

    def coerce_origin(value)
      components = origin_components(value)
      unless components.all? { |component| finite_integer?(component) }
        raise ArgumentError, 'origin components must be finite integers'
      end

      Vector.new(*components.map(&:to_i))
    end

    def origin_components(value)
      case value
      when Vector
        [value.x, value.y]
      when Array
        array_origin_components(value)
      when Hash
        hash_origin_components(value)
      else
        raise ArgumentError, 'origin must be a Vector, two-element Array, or Hash with x and y'
      end
    end

    def array_origin_components(value)
      raise ArgumentError, 'origin must contain exactly two components' unless value.length == 2

      value
    end

    def hash_origin_components(value)
      raise ArgumentError, 'origin must contain x and y components' unless value.key?(:x) && value.key?(:y)

      [value[:x], value[:y]]
    end

    def finite_integer?(value)
      value.is_a?(Numeric) && value.real? && value.finite? && value == value.to_i
    end

    def window_coordinates(coordinates)
      unexpected = coordinates.keys - window_coordinate_names
      raise ArgumentError, "unknown window coordinates: #{unexpected.join(', ')}" unless unexpected.empty?

      window_coordinate_names.map do |name|
        value = coordinates.fetch(name) { raise ArgumentError, "missing window coordinate: #{name}" }
        validate_coordinate(value, name)
        value
      end
    end

    def window_coordinate_names = %i[x y]

    def validate_coordinate(value, name)
      return if value.is_a?(Integer)

      raise ArgumentError, "#{name} must be an integer"
    end

    def validate_dimension(value, name)
      return if value.is_a?(Integer) && value.positive?

      raise ArgumentError, "#{name} must be a positive integer"
    end

    def phase_shifted_tile(horizontal_coordinate, vertical_coordinate)
      image = tile.image
      horizontal_phase = plane_phase(horizontal_coordinate, origin.x, image.columns)
      vertical_phase = plane_phase(vertical_coordinate, origin.y, image.rows)

      image.roll(-horizontal_phase, -vertical_phase)
    end

    def plane_phase(coordinate, plane_origin, tile_length) = (coordinate - plane_origin.to_i) % tile_length

    def transparent_canvas(width, height)
      Magick::Image.new(width, height) { |image| image.background_color = 'transparent' }.tap do |image|
        image.alpha(Magick::ActivateAlphaChannel)
      end
    end
  end
end
