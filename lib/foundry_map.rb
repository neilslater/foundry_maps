# frozen_string_literal: true

require "nanoid"

require_relative "foundry_map/version"
require_relative "foundry_map/hash_utils"
require_relative "foundry_map/vector"
require_relative "foundry_map/wall_segment"
require_relative "foundry_map/graphic"
require_relative "foundry_map/texture_plane"
require_relative "foundry_map/feature"
require_relative "foundry_map/map"

# Tools for building deterministic, composable battlemap data and graphics.
module FoundryMap
  # Base error for failures raised by FoundryMap.
  class Error < StandardError; end
end
