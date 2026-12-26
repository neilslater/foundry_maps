# frozen_string_literal: true

require 'json'

# Keep reports separate from SimpleCov's Ruby results.
module WoodlandCoverage
  extend Rake::FileUtilsExt

  REPORT = 'coverage/cpp'
  SOURCES = Dir['ext/woodland/*.{cpp,hpp}'].freeze

  def self.prepare
    rm_r REPORT if File.exist?(REPORT)
    sh 'gcovr', '--version'
    gcov = WoodlandBuild.compiler('-print-prog-name=gcov')
    sh gcov, '--version'
    gcov
  end

  def self.report(gcov)
    mkdir_p REPORT
    sh 'gcovr', '--gcov-executable', gcov, '--root', '.', '--filter', 'ext/woodland/',
       '--html-details', "#{REPORT}/index.html", '--xml', "#{REPORT}/cobertura.xml",
       '--txt', "#{REPORT}/summary.txt", '--json-summary', "#{REPORT}/summary.json", '--print-summary'
    verify
  end

  def self.verify
    %w[index.html cobertura.xml summary.txt summary.json].each do |file|
      abort "Missing native report: #{file}" unless File.size?("#{REPORT}/#{file}")
    end
    verify_summary
  end

  def self.verify_summary
    summary = JSON.parse(File.read("#{REPORT}/summary.json"))
    missing = SOURCES - summary.fetch('files').map { |file| file.fetch('filename') }
    abort "Missing native coverage: #{missing.join(', ')}" unless missing.empty?
    return if summary.fetch('line_covered').positive? && summary.fetch('branch_covered').positive?

    abort 'Empty native line or branch coverage'
  end
end
