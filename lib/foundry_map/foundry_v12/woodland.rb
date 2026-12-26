# frozen_string_literal: true

module FoundryMap
  module FoundryV12
    # Import settings and wall vocabulary of the tested v12 woodland Scene.
    class Woodland
      # Decode a single closed local wall ring with a consistent movement mode.
      def self.ring(rows, size)
        raise ArgumentError, 'expected wall ring' unless rows.is_a?(Array) && rows.length >= 3

        rows.each { |row| validate_segment(row, size) }
        validate_ring(rows)
        rows
      end

      def self.validate_ring(rows)
        raise ArgumentError, 'mixed movement' unless rows.map { |row| row['move'] }.uniq.one?
        raise ArgumentError, 'open ring' unless rows.zip(rows.rotate).all? { |a, b| a['c'].last(2) == b['c'].first(2) }
      end

      def self.validate_segment(row, size)
        unless row.is_a?(Hash) && row.keys.sort == (WallSegment::DEFAULTS.keys + ['c']).sort
          raise ArgumentError,
                'invalid segment'
        end

        coords = row['c']
        validate_coordinates(coords, size)
        settings = row.except('c', 'move', 'sight', 'light', 'sound')
        raise ArgumentError, 'invalid settings' unless WallSegment::DEFAULTS.slice(*settings.keys) == settings

        validate_modes(row)
      end

      def self.validate_coordinates(coords, size)
        raise ArgumentError, 'invalid coordinates' unless coords.is_a?(Array) && coords.length == 4
        raise ArgumentError, 'degenerate segment' if coords.first(2) == coords.last(2)

        coords.zip(size * 2) do |value, limit|
          raise ArgumentError, 'wall outside asset' unless value.is_a?(Numeric) && value.between?(0, limit)
        end
      end

      def self.validate_modes(row)
        raise ArgumentError, 'invalid movement' unless [0, 20].include?(row['move'])
        raise ArgumentError, 'invalid light' unless [10, 20].include?(row['light'])
        raise ArgumentError, 'invalid perception' unless row.values_at('sight', 'sound') == [10, 10]
      end

      private_class_method :validate_ring, :validate_segment, :validate_coordinates, :validate_modes

      # Build a detached Scene document, preserving core serializer defaults for other callers.
      def self.scene(name, walls, background, difficulty)
        scene = SceneSerializer.new(name: name, background_src: background, width: 4000, height: 4000,
                                    grid_size: 100, grid_distance: 5, grid_units: 'ft', walls: walls).to_h
        scene['grid'].merge!('alpha' => 0.3, 'thickness' => 3)
        scene['flags'] = {
          'levels' => { 'backgroundElevation' => 0, 'lightMasking' => false, 'weatherElevation' => nil },
          'wall-height' => { 'advancedVision' => false }
        }
        scene['tiles'] << tile(difficulty) if difficulty
        scene
      end

      def self.tile(source)
        alphabet = '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
        {
          '_id' => Nanoid.generate(size: 16, alphabet: alphabet),
          'texture' => { 'src' => source, 'anchorX' => 0.5, 'anchorY' => 0.5, 'offsetX' => 0, 'offsetY' => 0,
                         'fit' => 'fill', 'scaleX' => 1, 'scaleY' => 1, 'rotation' => 0, 'tint' => '#ffffff',
                         'alphaThreshold' => 0.75 },
          'x' => 0, 'y' => 0, 'width' => 4000, 'height' => 4000, 'elevation' => 0, 'sort' => 0,
          'rotation' => 0, 'alpha' => 0.4, 'hidden' => false, 'locked' => false,
          'occlusion' => { 'mode' => 0, 'alpha' => 0 }, 'restrictions' => { 'light' => false, 'weather' => false },
          'video' => { 'loop' => true, 'autoplay' => true, 'volume' => 0 },
          'flags' => { 'betterroofs' => { 'brMode' => false, 'occlusionLinkId' => '', 'occlusionLinkSource' => false },
                       'levels' => { 'rangeTop' => nil, 'showIfAbove' => false, 'showAboveRange' => nil,
                                     'noCollision' => false, 'noFogHide' => false, 'isBasement' => false,
                                     'allWallBlockSight' => true } }
        }
      end

      private_class_method :tile
    end
  end
end
