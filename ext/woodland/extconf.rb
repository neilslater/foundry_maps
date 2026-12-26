# frozen_string_literal: true

require 'mkmf'

$CXXFLAGS << ' -std=c++17'
case ENV.fetch('FOUNDRY_MAP_NATIVE_MODE', 'release')
when 'release'
  $CXXFLAGS << ' -O3'
when 'lint'
  # Ruby 4.0's gc.h has an unused parameter. Keep project headers under -Werror.
  $INCFLAGS = $INCFLAGS.gsub(/-I(?=\$\((?:arch_)?hdrdir\))/, '-isystem ')
  $CXXFLAGS << ' -O0 -g -Wall -Wextra -Wpedantic -Wformat=2 -Werror'
when 'coverage'
  $CXXFLAGS << ' -O0 -g --coverage'
  $LDFLAGS << ' --coverage'
when 'sanitize'
  $CXXFLAGS << ' -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined -fno-omit-frame-pointer'
  $LDFLAGS << ' -fsanitize=address,undefined'
else
  abort "Unknown FOUNDRY_MAP_NATIVE_MODE: #{ENV.fetch('FOUNDRY_MAP_NATIVE_MODE')}"
end

create_makefile('foundry_map/woodland_native')
