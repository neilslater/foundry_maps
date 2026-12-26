# frozen_string_literal: true

require 'nanoid'

require_relative 'foundry_map/version'
require_relative 'foundry_map/hash_utils'
require_relative 'foundry_map/vector'
require_relative 'foundry_map/polyline'
require_relative 'foundry_map/placement_transform'
require_relative 'foundry_map/seed_deriver'
require_relative 'foundry_map/wall_segment'
require_relative 'foundry_map/graphic'
require_relative 'foundry_map/texture_plane'
require_relative 'foundry_map/raster_mask'
require_relative 'foundry_map/difficulty_grid'
require_relative 'foundry_map/placement/conflict_rules'
require_relative 'foundry_map/placement/evaluator'
require_relative 'foundry_map/feature'
require_relative 'foundry_map/map'
require_relative 'foundry_map/foundry_v12/scene_serializer'

# Tools for building deterministic, composable battlemap data and graphics.
module FoundryMap
  # Base error for failures raised by FoundryMap.
  class Error < StandardError; end
end
require_relative 'foundry_map/mixed_woodland'
