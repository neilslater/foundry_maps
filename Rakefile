# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)

require "rubocop/rake_task"

RuboCop::RakeTask.new

require "yard"

YARD::Rake::YardocTask.new

desc "Fail when Ruby API objects lack YARD documentation"
task :yard_check do
  YARD::Registry.clear
  YARD.parse("lib/**/*.rb")
  documented_types = %i[class module method constant]
  undocumented = YARD::Registry.all.select do |object|
    public_object = object.type != :method || object.visibility == :public
    documented = !object.docstring.empty? || !object.tags.empty?
    documented_types.include?(object.type) && public_object && !documented
  end
  abort "Undocumented API:\n#{undocumented.map(&:path).sort.join("\n")}" unless undocumented.empty?
end

desc "Check bundled gems for known vulnerabilities"
task :audit do
  sh "bundle exec bundle-audit check --update"
end

task default: %i[spec rubocop]
