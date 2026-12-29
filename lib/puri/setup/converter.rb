# frozen_string_literal: true

module Puri
  module Setup
    # Whether there's a container for Puri to convert office files in, podman's or docker's
    # (`D_extractors`):
    #
    #   Converter.new.check.text   # => "podman, /usr/bin/podman, which reads the office files …"
    #                              # or "Without podman, Puri can't read an office file …"
    #
    # Only a warning: Puri starts and answers without, and GNOME's index has the text of the files
    # in the documents folder. A Flatpak has neither, whatever the host has, and no converter of its
    # own yet, so there it says that and names nothing to install.
    class Converter
      # @return [Array<String>] either will do, as for `Pikuri::Extractors::Documents.runtime`
      RUNTIMES = %w[podman docker].freeze

      # @param env [#[]] where `PATH` comes from
      # @param sandboxed [Boolean] whether Puri runs as a Flatpak
      def initialize(env: ENV, sandboxed: Puri.flatpak?)
        @path = env['PATH'].to_s
        @sandboxed = sandboxed
      end

      # @return [Puri::Setup::Check]
      def check
        at = { id: 'converter', about: 'documents' }
        if @sandboxed
          return Check.note("Installed as a Flatpak, Puri can't yet read an office file GNOME's file index doesn't " \
                            'hold, such as one attached to a mail. A PDF it can.', **at)
        end

        runtime = RUNTIMES.product(@path.split(File::PATH_SEPARATOR)).map { |name, dir| File.join(dir, name) }
                          .find { File.file?(_1) && File.executable?(_1) }
        if runtime
          return Check.done("#{File.basename(runtime)}, #{Terminal.tilde(runtime)}, which reads the office files " \
                            "GNOME's file index doesn't hold", **at)
        end

        Check.note("Without podman, Puri can't read an office file GNOME's file index doesn't hold, such as one " \
                   "attached to a mail. To install it:\n\n    sudo apt install podman\n", **at)
      end
    end
  end
end
