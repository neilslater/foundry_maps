# frozen_string_literal: true

require "rmagick"
require_relative "graphic/apply_mask"
require_relative "graphic/composite"
require_relative "graphic/rotate"

module FoundryMap
  # Wrapper around RMagick providing helpful image manipulation combinations for map making.
  #
  # - Methods that accept a "graphic" input will accept:
  #     - String file path
  #     - Magick::Image
  #     - Magick::ImageList
  #     - FoundryMap::Graphic
  #
  class Graphic
    # @return [Magick::Image] wrapped image
    attr_reader :image

    include ApplyMask
    include Composite
    include Rotate

    # @param image_or_graphic [String, Magick::Image, Magick::ImageList, FoundryMap::Graphic]
    # @param clone [Boolean] whether to clone image inputs before wrapping them
    # @return [FoundryMap::Graphic]
    def initialize(image_or_graphic, clone: true)
      @image = clone ? coerce_to_cloned_image(image_or_graphic) : coerce_to_image(image_or_graphic)
    end

    # Make a deep copy of the object + image.
    # @return [FoundryMap::Graphic]
    def clone
      self.class.new(image)
    end

    # Load an image from file
    # @param file_name [String]
    # @return [FoundryMap::Graphic]
    def self.load(file_name)
      new(file_name)
    end

    # Write current image to a file.
    # @param file_name [String]
    # @return [nil]
    def save(file_name)
      image.write(file_name)
      nil
    end

    private

    # Coerce value to a FoundryMap::Graphic
    def coerce_to_graphic(value)
      return value if value.is_a?(self.class)

      self.class.new(value)
    end

    # Coerce value to Magick::Image
    def coerce_to_image(value)
      case value
      when String then read_image(value)
      when Magick::Image then value
      when self.class then value.image
      when Magick::ImageList then value.first
      else
        raise ArgumentError, "Unsupported image type: #{value.class}"
      end
    end

    # Coerce value to Magick::Image with implicit clone
    def coerce_to_cloned_image(value)
      case value
      when String then read_image(value)
      when Magick::Image then value.copy
      when self.class then value.image.copy
      when Magick::ImageList then value.first.copy
      else
        raise ArgumentError, "Unsupported image type: #{value.class}"
      end
    end

    def read_image(path)
      Magick::Image.read(path).first
    rescue StandardError => e
      raise ArgumentError, "Failed to read image '#{path}': #{e.message}"
    end
  end
end
