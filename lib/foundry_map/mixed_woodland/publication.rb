# frozen_string_literal: true

require 'tempfile'

module FoundryMap
  class MixedWoodland
    # Cooperative locks on canonical siblings. Never remove someone else's lock.
    class Destinations
      # Output names in publication order, Scene last.
      attr_reader :paths

      # Resolve symlinked parents and track aliases with the input resources.
      def initialize(paths, inputs, overwrite, debug_dir: nil)
        @paths = paths.compact.transform_values { |path| canonical(path) }
        @inputs = inputs.map { |p| File.expand_path(p) }
        @overwrite = overwrite
        @locks = []
        @debug_dir = debug_dir
      end

      # Recheck existence and identity after acquiring every lock.
      def synchronize
        preflight
        paths.values.sort.each { |path| lock("#{path}.lock") }
        preflight
        yield
      ensure
        @locks.reverse_each { |path| File.unlink(path) } unless @preserve
      end

      # Keep recovery files locked while a failed rollback is unresolved.
      def preserve!
        @preserve = true
      end

      private

      def canonical(path)
        full = File.expand_path(path)
        directory = File.realpath(File.dirname(full))
        raise ArgumentError, "unwritable directory #{directory}" unless File.writable?(directory)

        File.join(directory, File.basename(full))
      end

      def lock(path)
        File.open(path, File::CREAT | File::EXCL | File::WRONLY, 0o600) do |io|
          @locks << path
          io.write(JSON.generate(pid: Process.pid, paths: paths))
        end
      rescue Errno::EEXIST
        raise Error, "Output locked at #{path}. Check its owner before removing a stale lock."
      end

      def preflight
        names = paths.values
        protected_names = names + names.map { |name| "#{name}.lock" }
        check_debug(protected_names) if @debug_dir
        protected_names.combination(2) { |a, b| distinct(a, b) }
        protected_names.product(@inputs) { |a, b| distinct(a, b) }
        names.each { |path| check_file(path) }
      end

      def check_debug(reserved)
        dir = File.expand_path(@debug_dir)
        until File.exist?(dir)
          parent = File.dirname(dir)
          if File.directory?(parent)
            name = File.join(File.realpath(parent), File.basename(dir))
            reserved.each { |dest| distinct(name, dest) }
          end
          dir = parent
        end
      end

      def check_file(path)
        raise ArgumentError, "symlink destination #{path}" if File.symlink?(path)
        return unless File.exist?(path)

        raise ArgumentError, "expected file #{path}" unless File.file?(path)
        raise ArgumentError, "#{path} exists, supply --overwrite to replace outputs" unless @overwrite
      end

      def distinct(first, second)
        return unless first == second || File.identical?(first, second)

        raise ArgumentError, "paths alias each other: #{first} and #{second}"
      end
    end

    # Stage and validate every artifact before any replacement. Hard-linked
    # sibling backups preserve the old bytes during each per-file rename.
    class Publication
      # Create an invocation with an optional diagnostic record.
      def initialize(destinations, record)
        @destinations = destinations
        @paths = destinations.paths
        @record = record
        @backups = {}
        @published = []
        @staged = {}
      end

      # Execute under the complete set of output locks.
      def write(&)
        @destinations.synchronize { transaction(&) }
      end

      private

      def transaction
        @paths.each { |key, path| @staged[key] = temporary(path) }
        yield @staged
        publish
      rescue StandardError => e
        rollback
        diagnostic(e) if @paths[:metadata]
        raise
      ensure
        cleanup unless @unresolved
      end

      def temporary(path)
        Tempfile.create(['.woodland-', File.extname(path)], File.dirname(path)).tap(&:close).path
      end

      def publish
        @record[:phase] = 'publication'
        backup_existing
        @paths.each do |key, path|
          File.rename(@staged.fetch(key), path)
          @published << key
        end
      end

      # Finish backing up every existing final before the first rename.
      def backup_existing
        @paths.each { |key, path| backup(key, path) if File.exist?(path) }
      end

      def backup(key, path)
        link = "#{@staged.fetch(key)}.backup"
        File.link(path, link)
        @backups[key] = link
      end

      def rollback
        @published.reverse_each do |key|
          path = @paths.fetch(key)
          @backups.key?(key) ? File.rename(@backups.fetch(key), path) : File.unlink(path)
        end
      rescue StandardError => e
        @unresolved = true
        @destinations.preserve!
        raise Error, "Rollback failed (#{e.message}). Recover #{@paths} from #{@backups} before removing locks."
      end

      def diagnostic(error)
        @record.merge!(status: 'failed', error: error.message)
        @record[:attempts] = error.attempts if error.is_a?(Exhausted)
        path = @paths.fetch(:metadata)
        @staged[:metadata] = temporary(path) unless staged_metadata?
        File.binwrite(@staged.fetch(:metadata), JSON.generate(@record))
        File.rename(@staged.fetch(:metadata), path)
      rescue StandardError => e
        warn "Could not save failure record: #{e.message}"
      end

      def staged_metadata?
        @staged[:metadata] && File.exist?(@staged[:metadata])
      end

      def cleanup
        (@staged.values + @backups.values).each do |file|
          FileUtils.rm_f(file)
        end
      end
    end
  end
end
