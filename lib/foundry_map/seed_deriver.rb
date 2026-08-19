# frozen_string_literal: true

require "digest"

module FoundryMap
  # Derives deterministic, independently named random-stream seeds.
  class SeedDeriver
    # Versioned domain separator for deterministic seed derivation.
    PREIMAGE_PREFIX = "foundry-map-rng-v1\0"

    # Allowed syntax for stable random-stream names.
    STREAM_NAME_PATTERN = %r{\A[a-z0-9][a-z0-9._/-]*\z}

    # Derive a SHA-256-backed integer seed without consuming global randomness.
    # @param root_seed [Integer] root seed
    # @param stream_name [String] stable lowercase stream name
    # @return [Integer] derived seed
    # @raise [ArgumentError] if the seed or stream name is invalid
    def self.derive(root_seed:, stream_name:)
      raise ArgumentError, "root_seed must be an Integer" unless root_seed.is_a?(Integer)
      unless stream_name.is_a?(String) && STREAM_NAME_PATTERN.match?(stream_name)
        raise ArgumentError, "stream_name must match #{STREAM_NAME_PATTERN.inspect}"
      end

      preimage = "#{PREIMAGE_PREFIX}#{root_seed}\0#{stream_name}".encode(Encoding::UTF_8)
      Digest::SHA256.hexdigest(preimage).to_i(16)
    end

    private_class_method :new
  end
end
