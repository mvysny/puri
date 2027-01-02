# frozen_string_literal: true

module Puri
  module Protocol
    # One thing Puri needs, as {SetupBackend#check} found it.
    #
    #   Check.new(id: 'documents', about: 'documents', state: 'todo',
    #             text: "GNOME's file index leaves out ~/Documents, your documents folder, …",
    #             action: "Add it to the index's Search Locations")
    #
    # @!attribute [r] id
    #   @return [String] what {SetupBackend#fix} takes
    # @!attribute [r] about
    #   @return [String] the setting it belongs to: `mail`, `documents`, `dictation`, `config`,
    #     `shortcut`, which Puri's settings lack, or `server:` and a {ServerSettings#id}
    # @!attribute [r] state
    #   @return [String] one of {STATES}: fine, a warning, needs the user, being fixed
    # @!attribute [r] text
    #   @return [String] plain text, perhaps with a link or a command to copy on a line of its own
    # @!attribute [r] action
    #   @return [String, nil] what {SetupBackend#fix} would do, for a button; nil when only the user can
    class Check < Data.define(:id, :about, :state, :text, :action)
      # @return [Array<String>]
      STATES = %w[done note todo busy].freeze

      # @param id [String]
      # @param about [String]
      # @param state [String] one of {STATES}
      # @param text [String]
      # @param action [String, nil]
      # @raise [ArgumentError] for any other state
      def initialize(id:, about:, state:, text:, action: nil)
        raise ArgumentError, "unknown check state: #{state.inspect}" unless STATES.include?(state)

        super
      end

      # @return [Boolean] whether it needs the user
      def todo? = state == 'todo'

      # @return [Boolean] whether {SetupBackend#fix} is at it
      def busy? = state == 'busy'
    end
  end
end
