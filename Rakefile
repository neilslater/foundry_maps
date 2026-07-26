# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)

require "rubocop/rake_task"

RuboCop::RakeTask.new

require "yard"

YARD::Rake::YardocTask.new

desc "Check bundled gems for known vulnerabilities"
task :audit do
  sh "bundle exec bundle-audit check --update"
end

task default: %i[spec rubocop]
