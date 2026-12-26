# frozen_string_literal: true

require_relative '../../support/woodland_fixture'

RSpec.describe FoundryMap::MixedWoodland::Obstacles do
  include_context 'with woodland files'

  def intersect?(col, row, move: 20)
    corridor = "\0".b * 640_000
    corridor.setbyte((row * 800) + col, 255)
    walls = ring.map { |row| FoundryMap::WallSegment.new(row.merge('move' => move)) }
    described_class.new(corridor).blocked?(walls)
  end

  it 'treats corner contact as blocking' do
    expect(intersect?(15, 15)).to be(true)
  end

  it 'detects a covered cell inside a ring' do
    expect(intersect?(19, 19)).to be(true)
  end

  it 'accepts a nearby wall with no contact' do
    expect(intersect?(14, 15)).to be(false)
  end

  it 'allows a passable ring' do
    expect(intersect?(19, 19, move: 0)).to be(false)
  end

  it 'keeps all wall segments of an edge placement including negative positions' do
    pack = FoundryMap::MixedWoodland::Biome.new(biome)
    candidate = FoundryMap::MixedWoodland::Candidate.new(pack.assets['oak-1'], 90)
    expect(candidate.walls(0, 0).map(&:c)).to eq([[-20, 20, 20, 20], [20, 20, 20, -20],
                                                  [20, -20, -20, -20], [-20, -20, -20, 20]])
  end

  it 'clips only the contribution of an edge crown to the exposure field' do
    pack = FoundryMap::MixedWoodland::Biome.new(biome)
    item = FoundryMap::MixedWoodland::Placed.new(pack.assets['oak-1'], 0, 0, 0, 1, 0, 0, 0, [])
    field = FoundryMap::MixedWoodland::Exposure.new([item]).bytes
    expect(field.getbyte(0)).to be < field.getbyte(-1)
  end
end
