# frozen_string_literal: true

module Puri
  module Protocol
    # A release newer than the Puri that runs.
    #
    # @!attribute [r] version
    #   @return [String] such as `0.2`
    # @!attribute [r] page
    #   @return [String] the URL where the user downloads it
    class Release < Data.define(:version, :page)
    end
  end
end
