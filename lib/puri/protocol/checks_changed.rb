# frozen_string_literal: true

module Puri
  module Protocol
    # Event: what {SetupBackend#check} or {SetupBackend#fix} found so far. Carries the whole list,
    # the last run's findings standing in for those not checked again yet.
    #
    # @!attribute [r] checks
    #   @return [Array<Puri::Protocol::Check>]
    # @!attribute [r] running
    #   @return [Boolean] whether more are on their way
    class ChecksChanged < Data.define(:checks, :running)
    end
  end
end
