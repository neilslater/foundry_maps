# frozen_string_literal: true

require 'mkmf'

create_makefile('foundry_map/woodland_native') do |lines|
  lines << "CXXFLAGS += -std=c++17 -O3\n"
end
