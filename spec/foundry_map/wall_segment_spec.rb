# frozen_string_literal: true

RSpec.describe FoundryMap::WallSegment do
  let(:defaults) { described_class::DEFAULTS }
  def vec(x_value, y_value) = FoundryMap::Vector.new(x_value, y_value)

  describe "required coordinates" do
    it "raises if no coordinates are provided" do
      expect { described_class.new }.to raise_error(ArgumentError, /requires c:/)
    end

    it "requires coordinates in the line value object" do
      expect { described_class::Line.new }.to raise_error(ArgumentError, /You must supply/)
    end

    it "accepts symbol-keyed hashes in the line value object" do
      line = described_class::Line.new(c_start: { x: 1, y: 2 }, c_end: { x: 3, y: 4 })
      expect(line.c).to eq([1, 2, 3, 4])
    end
  end

  describe "defaults (non-coordinate fields)" do
    it "initializes with documented defaults when c is supplied" do
      seg = described_class.new(c: [950, 1450, 950, 1900])

      expect(seg.c).to eq([950, 1450, 950, 1900])

      expect(seg.move).to eq(20)
      expect(seg.sight).to eq(20)
      expect(seg.sound).to eq(20)
      expect(seg.light).to eq(20)
      expect(seg.dir).to eq(0)
      expect(seg.door).to eq(0)
      expect(seg.ds).to eq(0)
      expect(seg.threshold).to eq({ "light" => nil, "sight" => nil, "sound" => nil, "attenuation" => false })
      expect(seg.flags).to eq({})
      expect(seg.id).to match(/\A[A-Za-z0-9]{16}\z/)
    end

    it "does not mutate DEFAULTS when overriding attributes" do
      snapshot = Marshal.load(Marshal.dump(defaults))

      described_class.new(
        c: [0, 0, 10, 10],
        threshold: { light: 5 }
      )

      expect(described_class::DEFAULTS).to eq(snapshot)
    end
  end

  describe "#initialize" do
    it "accepts symbol keys and deep merges nested hashes" do
      seg = described_class.new(
        c: [1, 2, 3, 4],
        move: 99,
        threshold: { sight: 42, attenuation: true }
      )

      expect(seg.c).to eq([1, 2, 3, 4])
      expect(seg.move).to eq(99)
      expect(seg.threshold).to eq({
                                    "light" => nil,
                                    "sight" => 42,
                                    "sound" => nil,
                                    "attenuation" => true
                                  })
    end

    it "leaves unspecified keys at their default values" do
      seg = described_class.new(c: [1, 1, 2, 2], move: 0)

      expect(seg.move).to eq(0)
      expect(seg.sight).to eq(20) # still default
    end

    it "stringifies hashes nested inside arrays" do
      segment = described_class.new(c: [1, 2, 3, 4], flags: { entries: [{ enabled: true }] })
      expect(segment.flags).to eq("entries" => [{ "enabled" => true }])
    end

    it "can accept c_start/c_end as vectors/hashes" do
      seg = described_class.new(c_start: { x: 10, y: 20 }, c_end: FoundryMap::Vector.new(30, 40))
      expect(seg.c).to eq([10, 20, 30, 40])
    end

    it "accepts array coordinate pairs and defaults missing components" do
      expect(described_class.new(c_start: [1], c_end: [2, 3]).c).to eq([1, 0, 2, 3])
    end

    it "accepts hashes with string coordinate keys" do
      segment = described_class.new(c_start: { "x" => 1, "y" => 2 }, c_end: { "x" => 3, "y" => 4 })
      expect(segment.c).to eq([1, 2, 3, 4])
    end

    it "coerces scalar coordinate pairs through Vector" do
      expect(described_class.new(c_start: 1, c_end: 2).c).to eq([0, 0, 0, 0])
    end

    it "rejects malformed Foundry coordinate arrays" do
      expect { described_class.new(c: [1, 2]) }.to raise_error(ArgumentError, /Array of 4 numbers/)
    end
  end

  describe ".standard" do
    it "sets only the provided coordinates" do
      seg = described_class.standard(c: [5, 6, 7, 8])
      expect(seg.c).to eq([5, 6, 7, 8])
      expect(seg.move).to eq(20)
      expect(seg.sight).to eq(20)
    end
  end

  describe ".passable_terrain" do
    it "sets move: 0 and sight: 10 and sound: 10" do
      seg = described_class.passable_terrain(c: [1, 1, 2, 2])
      expect(seg.c).to eq([1, 1, 2, 2])
      expect(seg.move).to eq(0)
      expect(seg.sight).to eq(10)
      expect(seg.sound).to eq(10)
    end
  end

  describe ".impassable_terrain" do
    it "sets sight: 10 and sound: 10, keeps default move" do
      seg = described_class.impassable_terrain(c: [9, 9, 10, 10])
      expect(seg.c).to eq([9, 9, 10, 10])
      expect(seg.sight).to eq(10)
      expect(seg.sound).to eq(10)
      expect(seg.move).to eq(20)
    end
  end

  describe ".from_json" do
    it "constructs an instance from a JSON string" do
      json = {
        c: [11, 12, 13, 14],
        move: 1,
        sight: 2,
        sound: 3,
        light: 4,
        dir: 5,
        door: 6,
        ds: 7,
        threshold: { light: 8, sight: 9, sound: 10, attenuation: true },
        flags: { "foo" => "bar" }
      }.to_json

      seg = described_class.from_json(json)

      expect(seg.c).to eq([11, 12, 13, 14])
      expect(seg.move).to  eq(1)
      expect(seg.sight).to eq(2)
      expect(seg.sound).to eq(3)
      expect(seg.light).to eq(4)
      expect(seg.dir).to   eq(5)
      expect(seg.door).to  eq(6)
      expect(seg.ds).to    eq(7)
      expect(seg.threshold).to eq({
                                    "light" => 8, "sight" => 9, "sound" => 10, "attenuation" => true
                                  })
      expect(seg.flags).to eq({ "foo" => "bar" })
    end

    it "raises if coordinates are missing" do
      json = { move: 0 }.to_json
      expect { described_class.from_json(json) }.to raise_error(ArgumentError, /requires c:/)
    end
  end

  describe "#to_h" do
    it "returns a Hash with string keys shaped like Foundry expects" do
      seg = described_class.new(
        c: [21, 22, 23, 24],
        move: 20,
        threshold: { sound: 12 },
        _id: "hello"
      )

      expect(seg.to_h).to eql({
                                "c" => [21, 22, 23, 24],
                                "move" => 20,
                                "sight" => 20,
                                "sound" => 20,
                                "light" => 20,
                                "dir" => 0,
                                "door" => 0,
                                "ds" => 0,
                                "flags" => {},
                                "threshold" => {
                                  "light" => nil,
                                  "sight" => nil,
                                  "sound" => 12,
                                  "attenuation" => false
                                },
                                "_id" => "hello"
                              })
    end
  end

  describe "#to_json" do
    it "serializes to JSON matching #to_h" do
      seg = described_class.new(c: [1, 2, 3, 4], sight: 7, flags: { "a" => 1 })
      expect(JSON.parse(seg.to_json)).to eq(seg.to_h)
    end
  end

  describe "#fresh_id!" do
    it "generates a new nanoid" do
      seg = described_class.new(c: [21, 22, 23, 24], _id: "original_id")
      seg.fresh_id!
      expect(seg.id).not_to eql "original_id"
      expect(seg.id).to match(/\A[A-Za-z0-9]{16}\z/)
    end
  end

  describe "#clone" do
    it "creates a deep copy with the same values (including id) and independent hashes" do
      seg = described_class.new(
        c: [30, 31, 32, 33],
        move: 1, sight: 2, sound: 3, light: 4,
        dir: 5, door: 6, ds: 7,
        threshold: { light: 8, sight: 9, sound: 10, attenuation: true },
        flags: { "alpha" => "beta" },
        _id: "same_id"
      )

      copy = seg.clone

      expect(copy).not_to be(seg)
      expect(copy.id).to eq("same_id")
      expect(copy.c).to eq(seg.c)
      expect(copy.to_h).to eq(seg.to_h)

      seg.threshold["light"] = 999
      seg.flags["alpha"] = "changed"

      expect(copy.threshold["light"]).to eq(8)
      expect(copy.flags["alpha"]).to eq("beta")
    end
  end
end
