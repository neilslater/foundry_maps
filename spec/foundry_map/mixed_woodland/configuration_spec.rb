# frozen_string_literal: true

require_relative '../../support/woodland_fixture'
require_relative '../../acceptance/paths'

RSpec.describe FoundryMap::MixedWoodland::Configuration do
  include_context 'with woodland files'

  let(:input) { JSON.parse(File.read(config)) }

  def parse(data)
    described_class.new(save('input.json', data)).data
  end

  { 'format' => 1, 'scene_name' => ' ', 'seed' => 0.5, 'map' => {}, 'unknown' => 0,
    'branches' => 'north' }.each do |key, value|
    it "rejects an invalid #{key}" do
      expect { parse(input.merge(key => value)) }.to raise_error(ArgumentError, /input.json/)
    end
  end

  { 'id' => 'bad name', 'windiness' => 101, 'width_squares' => 0.99, 'bearing_degrees' => -361 }.each do |key, value|
    it "rejects a branch with invalid #{key}" do
      input['branches'].first[key] = value
      expect { parse(input) }.to raise_error(ArgumentError, /input.json/)
    end
  end

  [nil, [], -1, 2**63].each do |value|
    it "rejects #{value.inspect} as a seed" do
      expect { parse(input.merge('seed' => value)) }.to raise_error(ArgumentError, /seed/)
    end
  end

  it 'requires a document' do
    expect { parse([]) }.to raise_error(ArgumentError, /object/)
  end

  it 'requires a seed' do
    expect { parse(input.except('seed')) }.to raise_error(ArgumentError, /missing seed/)
  end

  it 'requires distinct ids' do
    input['branches'] << input['branches'].first
    expect { parse(input) }.to raise_error(ArgumentError, /duplicate branch/)
  end

  it 'limits branch count' do
    expect { parse(Paths.configuration(1, Array.new(7, [0, 1, 1]))) }.to raise_error(ArgumentError, /six/)
  end

  [0, 360, -360, 19.99, 340.01].each do |angle|
    it "enforces separation across north for #{angle}" do
      config = Paths.configuration(0, [[0, 1, 0], [angle, 3, 100]])
      expect { parse(config) }.to raise_error(ArgumentError, /bearing/)
    end
  end

  { 'bearing_degrees' => ['north', 360.001], 'width_squares' => [0.999, 3.001],
    'windiness' => [-0.001, 100.001] }.each do |key, values|
    values.each do |value|
      it "reports the offending field for #{key} #{value}" do
        input['branches'].first[key] = value
        expect { parse(input) }.to raise_error(ArgumentError, /#{key}/)
      end
    end
  end

  it 'recognizes coincident normalized bearings' do
    data = Paths.configuration(0, [[-10, 1, 0], [350, 3, 100]])
    expect { parse(data) }.to raise_error(ArgumentError, /duplicate bearing/)
  end

  it 'accepts the negative bearing limit and zero seed' do
    data = Paths.configuration(0, [[-360, 1, 0], [20, 3, 100]])
    expect(parse(data)['branches'].first['bearing_degrees']).to eq(0)
  end

  it 'rejects an invalid branch instead of treating it as empty' do
    expect { parse(input.merge('branches' => [nil])) }.to raise_error(ArgumentError, /branch id/)
  end

  it 'rejects an incomplete branch' do
    input['branches'].first.delete('width_squares')
    expect { parse(input) }.to raise_error(ArgumentError, /missing width_squares/)
  end

  it 'normalizes full turns and accepts inclusive limits' do
    data = Paths.configuration((2**63) - 1, [[-20, 1, 0], [360, 3, 100]])
    expect(parse(data)['branches'].map { |arm| arm['bearing_degrees'] }).to eq([0, 340])
  end
end
