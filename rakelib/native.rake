# frozen_string_literal: true

require_relative 'woodland_build'
require_relative 'woodland_coverage'

namespace :c do
  desc 'Compile woodland with C++17 warnings as errors'
  task :lint do
    WoodlandBuild.check_compiler(:lint)
    WoodlandBuild.build('lint')
  end

  desc 'Rebuild the release extension and check it loads without instrumentation'
  task :release do
    WoodlandBuild.build('release')
    sh({ 'LD_PRELOAD' => nil }, RbConfig.ruby, '-Ilib', '-rfoundry_map', '-e',
       'abort unless $LOADED_FEATURES.include?(File.realpath(ARGV.first))',
       File.join(WoodlandBuild::DIRECTORY, WoodlandBuild::BINARY))
  end

  desc 'Run all specs and measure woodland C++ coverage (Linux/GCC)'
  task :coverage do
    WoodlandBuild.check_compiler(:coverage)
    gcov = WoodlandCoverage.prepare
    WoodlandBuild.build('coverage')
    WoodlandBuild.specs
    WoodlandCoverage.report(gcov)
  end

  desc 'Run all specs under ASan and fatal UBSan (Linux/GCC)'
  task :sanitize do
    WoodlandBuild.check_compiler(:sanitize)
    env = WoodlandBuild.sanitizers
    WoodlandBuild.build('sanitize')
    WoodlandBuild.specs(env)
  end
end
