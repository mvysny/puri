# frozen_string_literal: true

module Puri
  module Setup
    # What one of the {Checks} found, for `bin/setup` to print and the windows to show, with its fix
    # when there's one that needs no sudo:
    #
    #   check = Check.todo("Dictation's model, …, isn't downloaded.", id: 'dictation', about: 'dictation',
    #                      action: 'Download it from Hugging Face, 488 MB') { |progress| … }
    #   check.text                                     # `bin/setup` asks "#{text} #{action}?"
    #   check = check.fix.call(->(fetched, total) { bar.update(fetched) })   # => the Check it ends as
    #
    # @!attribute [r] id
    #   @return [String] see {Protocol::Check#id}
    # @!attribute [r] about
    #   @return [String] see {Protocol::Check#about}
    # @!attribute [r] state
    #   @return [String] `done`, `note` or `todo`, see {Protocol::Check#state}
    # @!attribute [r] text
    #   @return [String] see {Protocol::Check#text}
    # @!attribute [r] action
    #   @return [String, nil] see {Protocol::Check#action}
    # @!attribute [r] fix
    #   @return [Proc, nil] does the `action`, given a Proc that takes a download's bytes so far and
    #     in all, and returns the {Check} it ends as; nil without an `action`
    class Check < Data.define(:id, :about, :state, :text, :action, :fix)
      # @param text [String] what is fine
      # @param id [String]
      # @param about [String]
      # @return [Puri::Setup::Check]
      def self.done(text, id:, about:) = new(id:, about:, state: 'done', text:, action: nil, fix: nil)

      # @param text [String] a warning the user may act on, or not
      # @param id [String]
      # @param about [String]
      # @return [Puri::Setup::Check]
      def self.note(text, id:, about:) = new(id:, about:, state: 'note', text:, action: nil, fix: nil)

      # @param text [String] what the user must do before Puri works fully
      # @param id [String]
      # @param about [String]
      # @param action [String, nil]
      # @param fix [Proc, nil]
      # @return [Puri::Setup::Check]
      def self.todo(text, id:, about:, action: nil, &fix) = new(id:, about:, state: 'todo', text:, action:, fix:)

      # @return [Puri::Protocol::Check]
      def to_protocol = Protocol::Check.new(id:, about:, state:, text:, action:)
    end
  end
end
