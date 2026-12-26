# frozen_string_literal: true

require_relative '../../support/woodland_fixture'

RSpec.describe FoundryMap::MixedWoodland::Publication do
  include_context 'with woodland files'

  let(:paths) { %i[image difficulty_image metadata scene].to_h { |key| [key, path(key.to_s)] } }
  let(:record) { { phase: 'render' } }

  def destination(overwrite: false)
    FoundryMap::MixedWoodland::Destinations.new(paths, [config], overwrite)
  end

  def publish(target = destination)
    described_class.new(target, record).write do |files|
      files.each_value { |file| File.write(file, 'new') }
      yield if block_given?
    end
  end

  def fail_at(*targets)
    allow(File).to receive(:rename).and_wrap_original do |original, from, to|
      raise IOError, 'fault' if targets.include?(to)

      original.call(from, to)
    end
  end

  def check_rollback(key, existing)
    write_originals if existing
    fail_at(paths[key])
    expect { publish(destination(overwrite: existing)) }.to raise_error(IOError, /fault/)
    verify_finals(key, existing)
    expect(Dir.glob(path('{*.lock,.woodland-*}'))).to be_empty
  end

  def write_originals
    paths.each_value { |p| File.write(p, 'old') }
  end

  def verify_finals(key, existing)
    paths.except(:metadata).each_value do |p|
      expect(File.exist?(p) && File.read(p)).to eq(existing && 'old')
    end
    return if key == :metadata

    expect(read('metadata')).to include('status' => 'failed', 'phase' => 'publication')
  end

  %i[image difficulty_image metadata scene].each do |key|
    [true, false].each do |existing|
      it "rolls back at #{key} with prior files #{existing}", :aggregate_failures do
        if key == :metadata
          expect { check_rollback(key, existing) }.to output(/Could not save/).to_stderr
        else
          check_rollback(key, existing)
        end
      end
    end
  end

  it 'retains backups and locks on failed restoration', :aggregate_failures do
    write_originals
    fail_restoration
    expect { publish(destination(overwrite: true)) }.to raise_error(FoundryMap::Error, /Recover/)
    verify_recovery
  end

  def fail_restoration
    fail_at(paths[:scene])
    allow(File).to receive(:rename).with(/backup$/, paths[:metadata]).and_raise(IOError)
  end

  def verify_recovery
    expect(Dir.glob(path('*.lock')).size).to eq(4)
    expect(Dir.glob(path('.woodland-*.backup')).size).to eq(4)
    expect(read_metadata).to eq('new')
  end

  def read_metadata
    File.read(paths[:metadata])
  end

  it 'does not replace a stale lock or create a failure record', :aggregate_failures do
    File.write(path('scene.lock'), 'other')
    expect { publish }.to raise_error(FoundryMap::Error, /locked/)
    expect(Dir.children(path('.'))).to eq(['scene.lock'])
    expect(File.read(path('scene.lock'))).to eq('other')
  end

  it 'rejects a second writer and keeps the first set intact', :aggregate_failures do
    second = destination
    publish { expect { publish(second) }.to raise_error(FoundryMap::Error, /locked/) }
    expect { publish(second) }.to raise_error(ArgumentError, /overwrite/)
    expect(paths.values.map { |p| File.read(p) }).to eq(['new'] * 4)
  end

  it 'rechecks absent finals after acquiring the locks', :aggregate_failures do
    allow(File).to receive(:open).and_wrap_original do |original, file, *args, &block|
      File.write(paths[:scene], 'other') if file == path('scene.lock')
      original.call(file, *args, &block)
    end
    expect { publish }.to raise_error(ArgumentError, /overwrite/)
  end

  it 'does not change existing outputs without overwrite' do
    File.write(paths[:image], 'old')
    expect { publish }.to raise_error(ArgumentError, /overwrite/)
  end

  it 'overwrites a complete set and removes recovery files', :aggregate_failures do
    paths.each_value { |p| File.write(p, 'old') }
    publish(destination(overwrite: true))
    expect(Dir.children(path('.')).sort).to eq(paths.keys.map(&:to_s).sort)
    expect(File.read(paths[:scene])).to eq('new')
  end

  it 'cleans up a failed stage with no metadata', :aggregate_failures do
    paths.delete(:metadata)
    expect { publish { raise IOError } }.to raise_error(IOError)
    expect(Dir.children(path('.'))).to be_empty
  end

  it 'protects inputs through a hard link' do
    File.link(config, paths[:scene])
    expect { publish(destination(overwrite: true)) }.to raise_error(ArgumentError, /alias/)
  end

  it 'rejects a final that aliases a reserved lock' do
    paths[:scene] = path('image.lock')
    expect { publish }.to raise_error(ArgumentError, /alias/)
  end

  it 'rejects a directory as a final' do
    Dir.mkdir(paths[:scene])
    expect { publish }.to raise_error(ArgumentError, /expected file/)
  end

  it 'rejects a broken symlink' do
    File.symlink('nowhere', paths[:image])
    expect { publish }.to raise_error(ArgumentError, /symlink/)
  end

  it 'rejects an unwritable parent' do
    allow(File).to receive(:writable?).and_return(false)
    expect { publish }.to raise_error(ArgumentError, /unwritable/)
  end

  it 'preserves the primary cause if recording failure also fails', :aggregate_failures do
    fail_at(paths[:metadata])
    expect { expect { publish { raise ArgumentError, 'primary' } }.to raise_error(ArgumentError, /primary/) }
      .to output(/Could not save/).to_stderr
  end
end
