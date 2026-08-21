# frozen_string_literal: true

RSpec.describe FoundryMap::FoundryV12::SceneSerializer do
  subject(:serializer) do
    described_class.new(
      name: 'Example',
      background_src: 'worlds/example/maps/example.webp',
      width: 1000,
      height: 1000,
      grid_size: 100,
      grid_distance: 5,
      grid_units: 'ft',
      walls: []
    )
  end

  def mutable_scene(name:, source:, units:, wall:)
    described_class.new(name:, background_src: source, width: 10, height: 10, grid_size: 5,
                        grid_distance: 5, grid_units: units, walls: [wall])
  end

  def mutate_strings(*strings)
    strings.each { |string| string.replace('changed') }
  end

  def nested_wall_serializer
    wall = FoundryMap::WallSegment.new(c: [1, 2, 3, 4], flags: { nested: { value: 1 } },
                                       _id: 'AbCdEf0123456789')
    described_class.new(name: 'Scene', background_src: 'background.webp', width: 10, height: 10,
                        grid_size: 5, grid_distance: 5, grid_units: 'ft', walls: [wall])
  end

  def mutate_document(document)
    document['background']['src'].replace('changed')
    document['environment']['globalLight']['darkness']['min'] = 99
    document['walls'].first['flags']['nested']['value'] = 99
  end

  def mutable_inputs
    name = +'Scene'
    source = +'worlds/example/background.webp'
    units = +'ft'
    wall = FoundryMap::WallSegment.new(c: [1, 2, 3, 4], flags: { source: { mutable: true } },
                                       _id: 'AbCdEf0123456789')
    [name, source, units, wall, mutable_scene(name:, source:, units:, wall:)]
  end

  def mutate_wall(wall)
    wall.c = [9, 9, 9, 9]
    wall.flags['source']['mutable'] = false
  end

  def copied_input_state(document)
    [document['name'], document['background']['src'], document['grid']['units'],
     document['walls'].first['c'], document['walls'].first['flags']]
  end

  it 'matches the exact dedicated minimal Foundry v12 Scene fixture' do
    fixture = File.read(File.join(FIXTURE_DIR, 'map_json/MinimalSceneV12.json'))
    expect([serializer.to_h, serializer.to_json]).to all(be_json_equivalent_to(fixture))
  end

  it 'round-trips dimensions, square-grid settings, complete background source, and walls' do
    wall = FoundryMap::WallSegment.new(c: [1, 2, 300, 400], _id: 'AbCdEf0123456789')
    document = described_class.new(
      name: 'Forest',
      background_src: 'worlds/campaign/maps/forest.webp',
      width: 4000,
      height: 3000,
      grid_size: 100,
      grid_distance: 5.5,
      grid_units: 'metres',
      walls: [wall]
    )
    decoded = JSON.parse(document.to_json)

    expected = {
      'name' => 'Forest', 'width' => 4000, 'height' => 3000,
      'background' => include('src' => 'worlds/campaign/maps/forest.webp'),
      'grid' => include('type' => 1, 'size' => 100, 'distance' => 5.5, 'units' => 'metres'),
      'walls' => [wall.to_h]
    }
    expect(decoded).to include(expected).and have_valid_unique_foundry_ids
  end

  it 'omits generated identity, statistics, export provenance, and thumbnail URLs' do
    document = serializer.to_h
    actual = [document.key?('_id'), document.key?('_stats'), document['thumb'], document['flags'],
              document['flags'].key?('exportSource')]
    expect(actual).to eq([false, false, nil, {}, false])
  end

  it 'copies constructor inputs including mutable wall state' do
    name, source, units, wall, result = mutable_inputs
    mutate_strings(name, source, units)
    mutate_wall(wall)
    expect(copied_input_state(result.to_h)).to eq(['Scene', 'worlds/example/background.webp', 'ft', [1, 2, 3, 4],
                                                   { 'source' => { 'mutable' => true } }])
  end

  it 'returns semantically equivalent but distinct structures' do
    first = nested_wall_serializer.to_h
    second = nested_wall_serializer.to_h
    expect([first == second, first.equal?(second)]).to eq([true, false])
  end

  it 'returns deeply independently owned structures' do
    first, second = Array.new(2) { nested_wall_serializer.to_h }
    mutate_document(first)
    actual = [first.equal?(second), second['background']['src'],
              second['environment']['globalLight']['darkness']['min'],
              second['walls'].first['flags']['nested']['value']]
    expect(actual).to eq([false, 'background.webp', 0, 1])
  end

  describe 'validation' do
    def attributes
      {
        name: 'Scene',
        background_src: 'background.webp',
        width: 10,
        height: 10,
        grid_size: 5,
        grid_distance: 5,
        grid_units: 'ft',
        walls: []
      }
    end

    invalid_attributes = {
      name: ['', nil, 1], background_src: ['', nil, 1], grid_units: ['', nil, 1],
      width: [0, -1, 1.5, nil], height: [0, -1, 1.5, nil], grid_size: [0, -1, 1.5, nil]
    }
    invalid_attributes.each do |key, values|
      values.each_with_index do |value, index|
        it "rejects invalid #{key} value #{index}" do
          expect { described_class.new(**attributes, key => value) }.to raise_error(ArgumentError, /#{key}/)
        end
      end
    end

    it 'rejects non-positive, non-numeric, complex, and non-finite grid distances' do
      [0, -1, '5', Complex(1, 0), Float::INFINITY, Float::NAN].each do |grid_distance|
        expect { described_class.new(**attributes, grid_distance:) }
          .to raise_error(ArgumentError, /grid_distance/)
      end
    end

    it 'accepts a positive Rational grid distance as a JSON number' do
      result = described_class.new(**attributes, grid_distance: Rational(5, 2))
      expect(JSON.parse(result.to_json)['grid']['distance']).to eq(2.5)
    end

    it 'rejects non-array and non-WallSegment wall inputs' do
      [nil, {}, [Object.new]].each do |walls|
        expect { described_class.new(**attributes, walls:) }.to raise_error(ArgumentError, /walls/)
      end
    end
  end
end
