# frozen_string_literal: true

module Puri
  module Protocol
    # Event: {SetupBackend#newer_release} answers anew.
    #
    # @!attribute [r] release
    #   @return [Puri::Protocol::Release, nil] what it answers now
    class ReleaseChanged < Data.define(:release)
    end
  end
end
