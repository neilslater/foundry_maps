# frozen_string_literal: true

require_relative '../layer_validation'

module FoundryMap
  class Map
    # Validation routines for FoundryMap::Map.
    module Validation
      include LayerValidation
    end
  end
end
