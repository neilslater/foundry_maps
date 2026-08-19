# frozen_string_literal: true

RSpec.describe FoundryMap::FoundryV12::SceneSerializer do
  subject(:serializer) do
    described_class.new(
      name: "Example",
      background_src: "worlds/example/maps/example.webp",
      width: 1000,
      height: 1000,
      grid_size: 100,
      grid_distance: 5,
      grid_units: "ft",
      walls: []
    )
  end

  it "matches the exact dedicated minimal Foundry v12 Scene fixture" do
    fixture = File.read(File.join(FIXTURE_DIR, "map_json/MinimalSceneV12.json"))
    expect(serializer.to_h).to be_json_equivalent_to(fixture)
    expect(serializer.to_json).to be_json_equivalent_to(fixture)
  end

  it "round-trips dimensions, square-grid settings, complete background source, and walls" do
    wall = FoundryMap::WallSegment.new(c: [1, 2, 300, 400], _id: "AbCdEf0123456789")
    document = described_class.new(
      name: "Forest",
      background_src: "worlds/campaign/maps/forest.webp",
      width: 4000,
      height: 3000,
      grid_size: 100,
      grid_distance: 5.5,
      grid_units: "metres",
      walls: [wall]
    )
    decoded = JSON.parse(document.to_json)

    expect(decoded.values_at("name", "width", "height")).to eq(["Forest", 4000, 3000])
    expect(decoded["background"]["src"]).to eq("worlds/campaign/maps/forest.webp")
    expect(decoded["grid"].values_at("type", "size", "distance", "units")).to eq([1, 100, 5.5, "metres"])
    expect(decoded["walls"]).to eq([wall.to_h])
    expect(decoded).to have_valid_unique_foundry_ids
  end

  it "omits generated identity, statistics, export provenance, and thumbnail URLs" do
    document = serializer.to_h
    expect(document).not_to have_key("_id")
    expect(document).not_to have_key("_stats")
    expect(document["thumb"]).to be_nil
    expect(document["flags"]).to eq({})
    expect(document["flags"]).not_to have_key("exportSource")
  end

  it "copies constructor inputs including mutable wall state" do
    name = +"Scene"
    source = +"worlds/example/background.webp"
    units = +"ft"
    wall = FoundryMap::WallSegment.new(c: [1, 2, 3, 4], flags: { source: { mutable: true } },
                                       _id: "AbCdEf0123456789")
    result = described_class.new(name:, background_src: source, width: 10, height: 10, grid_size: 5,
                                 grid_distance: 5, grid_units: units, walls: [wall])
    name.replace("Changed")
    source.replace("changed")
    units.replace("changed")
    wall.c = [9, 9, 9, 9]
    wall.flags["source"]["mutable"] = false

    document = result.to_h
    expect(document["name"]).to eq("Scene")
    expect(document["background"]["src"]).to eq("worlds/example/background.webp")
    expect(document["grid"]["units"]).to eq("ft")
    expect(document["walls"].first["c"]).to eq([1, 2, 3, 4])
    expect(document["walls"].first["flags"]).to eq("source" => { "mutable" => true })
  end

  it "returns semantically equivalent but deeply independently owned structures" do
    wall = FoundryMap::WallSegment.new(c: [1, 2, 3, 4], flags: { nested: { value: 1 } },
                                       _id: "AbCdEf0123456789")
    result = described_class.new(name: "Scene", background_src: "background.webp", width: 10, height: 10,
                                 grid_size: 5, grid_distance: 5, grid_units: "ft", walls: [wall])
    first = result.to_h
    second = result.to_h
    expect(first).to eq(second)
    expect(first).not_to equal(second)
    first["background"]["src"].replace("changed")
    first["environment"]["globalLight"]["darkness"]["min"] = 99
    first["walls"].first["flags"]["nested"]["value"] = 99
    expect(second["background"]["src"]).to eq("background.webp")
    expect(second["environment"]["globalLight"]["darkness"]["min"]).to eq(0)
    expect(second["walls"].first["flags"]["nested"]["value"]).to eq(1)
  end

  describe "validation" do
    def attributes
      {
        name: "Scene",
        background_src: "background.webp",
        width: 10,
        height: 10,
        grid_size: 5,
        grid_distance: 5,
        grid_units: "ft",
        walls: []
      }
    end

    it "rejects empty or non-string name, background source, and units" do
      %i[name background_src grid_units].each do |key|
        ["", nil, 1].each do |value|
          expect { described_class.new(**attributes, key => value) }
            .to raise_error(ArgumentError, /#{key}/)
        end
      end
    end

    it "rejects non-positive and non-Integer pixel dimensions" do
      %i[width height grid_size].each do |key|
        [0, -1, 1.5, nil].each do |value|
          expect { described_class.new(**attributes, key => value) }
            .to raise_error(ArgumentError, /#{key}/)
        end
      end
    end

    it "rejects non-positive, non-numeric, complex, and non-finite grid distances" do
      [0, -1, "5", Complex(1, 0), Float::INFINITY, Float::NAN].each do |grid_distance|
        expect { described_class.new(**attributes, grid_distance:) }
          .to raise_error(ArgumentError, /grid_distance/)
      end
    end

    it "accepts a positive Rational grid distance as a JSON number" do
      result = described_class.new(**attributes, grid_distance: Rational(5, 2))
      expect(JSON.parse(result.to_json)["grid"]["distance"]).to eq(2.5)
    end

    it "rejects non-array and non-WallSegment wall inputs" do
      [nil, {}, [Object.new]].each do |walls|
        expect { described_class.new(**attributes, walls:) }.to raise_error(ArgumentError, /walls/)
      end
    end
  end
end
