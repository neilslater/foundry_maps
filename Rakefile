# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rubygems/package'
require 'rspec/core/rake_task'

RSpec::Core::RakeTask.new(:spec)

require 'rubocop/rake_task'

RuboCop::RakeTask.new

desc 'Reject unapproved RuboCop exceptions and malformed rationale comments'
task :rubocop_audit do
  sh 'bundle exec ncs-rubocop-conf-audit'
end

require 'yard'

YARD::Rake::YardocTask.new

desc 'Fail when Ruby API objects lack YARD documentation'
task :yard_check do
  YARD::Registry.clear
  YARD.parse('lib/**/*.rb')
  documented_types = %i[class module method constant]
  undocumented = YARD::Registry.all.select do |object|
    public_object = object.type != :method || object.visibility == :public
    documented = !object.docstring.empty? || !object.tags.empty?
    documented_types.include?(object.type) && public_object && !documented
  end
  abort "Undocumented API:\n#{undocumented.map(&:path).sort.join("\n")}" unless undocumented.empty?
end

desc 'Check bundled gems for known vulnerabilities'
task :audit do
  sh 'bundle exec bundle-audit check --update'
end

desc 'Build the gem and reject development-only packaged files'
task package_check: :build do
  gem_path = File.join('pkg', Gem::Specification.load('foundry_map.gemspec').file_name)
  files = Gem::Package.new(gem_path).spec.files
  sources = Dir['ext/woodland/*.{cpp,hpp}'] + ['ext/woodland/extconf.rb']
  abort 'Incorrect native package contents' unless files.grep(%r{\Aext/}).sort == sources.sort

  forbidden = files.grep(%r{\A(?:spec|coverage|doc|docs/agent|docs/images|AGENTS\.md)(?:/|\z)})
  abort "Development files packaged:\n#{forbidden.join("\n")}" unless forbidden.empty?
end

desc 'Run non-spec quality checks'
task quality: %i[rubocop rubocop_audit yard_check audit package_check]

desc 'Run the complete local quality suite'
task default: %i[c:lint spec quality]

desc 'Compile the mixed woodland numerical extension for this Ruby'
task :compile do
  WoodlandBuild.build('release')
end

desc 'Compile the native extension before running specs'
task spec: :compile
