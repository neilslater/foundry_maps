# frozen_string_literal: true

module FoundryMap
  class MixedWoodland
    # Reader for the reviewed woodland pack, with no directory-based discovery.
    class Biome
      include Validation

      # Only the original trial and its public successor share these rules.
      FORMATS = {
        'foundry-map/woodland-biome@1' => 'mixed-woodland@1',
        'local/forest-study@2' => 'forest-path-study-2'
      }.freeze

      # Validated inputs in authored priority order.
      attr_reader :types, :materials, :rules, :assets, :render, :identity, :resources, :shade_end

      # Load a pack, rejecting invalid variants even if never selected.
      def initialize(path)
        @resources = Resources.new(path)
        @assets = {}
        read_document(path) { |doc| load_manifest(doc) }
      end

      private

      def load_manifest(doc)
        fields(doc, %w[format id revision algorithm render_layers placement materials object_types])
        check_header(doc)
        @render = layer_ids(doc['render_layers'], %w[ground-object undergrowth canopy])
        placement(doc['placement'])
        @materials = Materials.new(doc['materials'], resources)
        load_types(doc['object_types'])
        identify(doc)
      end

      def identify(doc)
        digest = Digest::SHA256.hexdigest(JSON.generate(canonical(doc)))
        @identity = doc.slice('id', 'revision', 'algorithm').merge('sha256' => digest,
                                                                   'resources' => resources.checksums.sort.to_h)
      end

      def load_types(items)
        @types = items
        raise ArgumentError, 'empty object types' if ids(types, 'type').empty?

        @shade_end = types.rindex { |type| type['casts_shade'] }
        types.each_with_index { |type, index| load_type(type, index) }
      end

      def check_header(doc)
        check_pair(doc['format'], doc['algorithm'])
        directory = File.basename(File.dirname(resources.paths.first))
        raise ArgumentError, "pack id must match directory #{directory}" unless doc['id'] == directory

        text(doc['revision'], 'revision')
      end

      def check_pair(format, algorithm)
        return if FORMATS.key?(format) && FORMATS[format] == algorithm

        pairs = FORMATS.map { |key, value| "#{key} with #{value}" }
        raise ArgumentError, "unsupported biome format #{format.inspect} with algorithm #{algorithm.inspect}. " \
                             "foundry_map #{VERSION} supports #{pairs.join(' or ')}. " \
                             'Install a compatible pack or use the core version recommended by its author.'
      end

      def layer_ids(list, expected)
        names = ids(list, 'layer')
        list.each { |layer| fields(layer, %w[id]) }
        raise ArgumentError, "expected layers #{expected}" unless names.sort == expected.sort

        names
      end

      def placement(doc)
        fields(doc, %w[layers disallow_overlap])
        names = layer_ids(doc['layers'], %w[ground-claim low-foliage high-foliage])
        pairs = doc['disallow_overlap']
        valid = pairs.is_a?(Array) && pairs.length == 3 && names.all? { |n| pairs.include?([n, n]) }
        raise ArgumentError, 'expected self-conflicts' unless valid

        @rules = Placement::ConflictRules.new(layers: names, disallow_overlap: pairs)
      end

      def load_type(type, index)
        fields(type, %w[id variants density_per_100_squares render_layer], %w[light_preference casts_shade])
        raise ArgumentError, 'invalid render layer' unless render.include?(type['render_layer'])

        check_order(type, index)
        variants = type['variants']
        raise ArgumentError, 'empty variants' if ids(variants, 'variant').empty?

        variants.each { |v| register(v) }
      rescue ArgumentError => e
        raise ArgumentError, "#{type['id']} — #{e.message}"
      end

      def register(doc)
        id = doc['id']
        raise ArgumentError, "duplicate variant #{id}" if assets.key?(id)

        assets[id] = Variant.new(doc, resources)
      end

      def check_order(type, index)
        density = number(type['density_per_100_squares'], 'density', 0..)
        raise ArgumentError, 'positive density required' unless density.positive?

        validate_preference(type, index)
      end

      def validate_preference(type, index)
        casts = type.fetch('casts_shade', false)
        raise ArgumentError, 'casts_shade must be boolean' unless [true, false].include?(casts)

        preference = number(type.fetch('light_preference', 0), 'light preference', -1..1)
        return if preference.zero? || !shade_end || index > shade_end

        raise ArgumentError, "must follow shade producer #{types[shade_end]['id']}"
      end

      def canonical(value)
        case value
        when Hash then value.sort.to_h.transform_values { |v| canonical(v) }
        when Array then value.map { |v| canonical(v) }
        else value
        end
      end
    end
  end
end
