# frozen_string_literal: true

require 'open3'
require 'shellwords'

# Single translation unit. Rebuild it even for ordinary specs so a mode,
# compiler or Ruby change can never reuse the previous object.
module WoodlandBuild
  extend Rake::FileUtilsExt

  DIRECTORY = 'ext/woodland'
  BINARY = "woodland_native.#{RbConfig::CONFIG.fetch('DLEXT')}".freeze
  OUTPUTS = [BINARY, "#{BINARY}.dSYM", 'woodland.o', 'woodland.gcda', 'woodland.gcno', 'Makefile', 'mkmf.log'].freeze

  def self.clean
    rm_r(OUTPUTS.select { |path| File.exist?(path) || File.symlink?(path) })
  end

  def self.build(mode)
    Dir.chdir(DIRECTORY) do
      clean
      sh({ 'FOUNDRY_MAP_NATIVE_MODE' => mode }, RbConfig.ruby, 'extconf.rb')
      sh 'make', 'V=1'
      completed = File.size?(BINARY)
      abort "Missing #{BINARY}" unless completed
    ensure
      clean unless completed
    end
  end

  def self.compiler(*)
    command = Shellwords.split(RbConfig::CONFIG.fetch('CXX'))
    output, status = Open3.capture2e(*command, *)
    abort "Failed to query #{command}: #{output}" unless status.success?
    output.strip
  rescue Errno::ENOENT => e
    abort "Install the configured C++ compiler: #{e.message}"
  end

  def self.check_compiler(mode)
    version = compiler('--version')
    puts "CXX: #{RbConfig::CONFIG.fetch('CXX')} (#{version.lines.first.strip})"
    return if mode == :lint

    return if RUBY_PLATFORM.include?('linux') && version.match?(/gcc|g\+\+/i) && !version.match?(/clang/i)

    abort "c:#{mode} needs a Linux Ruby configured with GNU g++. Use the native CI image."
  end

  def self.sanitizers
    # Ruby loads libstdc++ too late for ASan to intercept __cxa_throw.
    libraries = %w[libasan.so libstdc++.so.6].map do |name|
      path = compiler("-print-file-name=#{name}")
      abort "Install #{name} for the configured GCC toolchain" unless File.file?(path)
      path
    end
    { 'LD_PRELOAD' => libraries.join(':'), 'ASAN_OPTIONS' => 'detect_leaks=0', 'FOUNDRY_MAP_DISABLE_SIMPLECOV' => '1' }
  end

  def self.specs(env = {})
    sh env, RbConfig.ruby, '-S', 'bundle', 'exec', 'rspec'
  end
end
