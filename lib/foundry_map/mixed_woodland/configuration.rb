# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Normalizes equivalent bearings and array permutations before any random draw.
    class Configuration
      include Validation

      # Single supported physical scale and canvas.
      MAP = { 'width_squares' => 40, 'height_squares' => 40, 'pixels_per_square' => 100,
              'grid_distance' => 5, 'grid_units' => 'ft' }.freeze

      # Normalized JSON-compatible input.
      attr_reader :data

      # Read and validate a mixed woodland configuration file.
      def initialize(path)
        @data = read_document(path) { |doc| normalize(doc) }
      end

      # Independent stream for one generation responsibility.
      def random(label)
        Random.new(SeedDeriver.derive(root_seed: data.fetch('seed'), stream_name: label))
      end

      private

      def check_header(doc)
        unless doc['format'] == 'foundry-map/mixed-woodland-config@1'
          raise ArgumentError, "unsupported format #{doc['format'].inspect}. Use foundry-map/mixed-woodland-config@1"
        end
        raise ArgumentError, "expected fixed map #{MAP}" unless doc['map'] == MAP
      end

      def normalize(doc)
        fields(doc, %w[format seed scene_name map branches])
        check_header(doc)
        raise ArgumentError, 'integer seed required' unless doc['seed'].is_a?(Integer)

        number(doc['seed'], 'seed', 0...(2**63))
        text(doc['scene_name'], 'scene_name')
        doc.merge('branches' => branches(doc['branches']))
      end

      def branches(items)
        ids(items, 'branch')
        raise ArgumentError, 'maximum six branches' if items.size > 6

        ordered = items.map { |item| branch(item) }.sort_by { |item| item.fetch('bearing_degrees') }
        ordered.combination(2) { |a, b| check_separation(a, b) }
        ordered
      end

      def check_separation(first, second)
        gap = second['bearing_degrees'] - first['bearing_degrees']
        raise ArgumentError, 'duplicate bearing' if gap.zero?
        raise ArgumentError, 'bearings must be at least 20 degrees apart' unless gap.between?(20, 340)
      end

      def branch(item)
        fields(item, %w[id bearing_degrees width_squares windiness])
        number(item['width_squares'], 'width_squares', 1..3)
        number(item['windiness'], 'windiness', 0..100)
        bearing = number(item['bearing_degrees'], 'bearing_degrees', -360..360)
        item.merge('bearing_degrees' => bearing % 360.0)
      end
    end
  end
end
