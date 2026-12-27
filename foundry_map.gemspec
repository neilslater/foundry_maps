# frozen_string_literal: true

require_relative 'lib/foundry_map/version'

Gem::Specification.new do |spec|
  spec.name = 'foundry_map'
  spec.version = FoundryMap::VERSION
  spec.authors = ['Neil Slater']
  spec.email = ['slobo777@gmail.com']

  spec.summary = 'Generate reproducible battlemaps and Foundry VTT Scenes with Ruby.'
  spec.description = <<~DESCRIPTION
    Build a woodland encounter from a seed, a map configuration and a local artwork pack.
    The foundry-map command and Ruby API export a WebP background, a Foundry VTT v12
    Scene with walls and an optional difficult terrain overlay. The companion gem
    foundry_map-mixed_woodland supplies the woodland artwork and example configurations.
  DESCRIPTION
  spec.homepage = 'https://github.com/neilslater/foundry_maps'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.3.0'

  spec.metadata['allowed_push_host'] = 'https://rubygems.org'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = 'https://github.com/neilslater/foundry_maps'
  spec.metadata['changelog_uri'] = 'https://github.com/neilslater/foundry_maps/blob/main/CHANGELOG.md'
  spec.metadata['documentation_uri'] = 'https://rubydoc.info/gems/foundry_map'
  spec.metadata['bug_tracker_uri'] = 'https://github.com/neilslater/foundry_maps/issues'
  spec.metadata['rubygems_mfa_required'] = 'true'

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?('docs/images/') ||
        f.start_with?(*%w[bin/ test/ spec/ features/ .git .github .dockerignore rakelib/ appveyor Gemfile])
    end
  end
  spec.extensions = ['ext/woodland/extconf.rb']
  spec.bindir = 'exe'
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  spec.add_dependency 'nanoid', '>= 2.0', '< 3.0'
  spec.add_dependency 'rmagick', '>= 6.1'
end
