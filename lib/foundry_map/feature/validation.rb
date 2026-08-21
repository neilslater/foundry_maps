# frozen_string_literal: true

require_relative '../layer_validation'

module FoundryMap
  class Feature
    # Validation routines for FoundryMap::Feature.
    module Validation
      include LayerValidation
    end
  end
end
