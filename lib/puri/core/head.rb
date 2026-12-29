# frozen_string_literal: true

module Puri
  module Core
    # Where the user is: at the session Core runs in, Desktop's head, or anywhere else, Puri
    # Web's (the branch `puri-web`), a browser on the box included, since a page can't open the box's
    # apps. What the agent may do on the box follows from it, here and nowhere else:
    #
    #   PikuriCore.from_config(config, store:, head: Head::REMOTE)
    #   Head::REMOTE.music?   # => false: Rhythmbox would play in a locked room
    #
    # Locality is necessary, not sufficient: a tool still needs what the box has, a Thunderbird
    # profile or a Rhythmbox the session bus can start.
    #
    # @!attribute [r] local
    #   @return [Boolean] whether the user sits at the session Core runs in
    class Head < Data.define(:local)
      # @return [Boolean] whether `play_music` plays in the box's Rhythmbox
      def music? = local

      # @return [Boolean] whether the box's mic is the user's, the prompt's
      def dictation? = local

      # @return [Boolean] whether a drafted mail or event is offered to the user's device as a
      #   button, which a replay draws again, rather than opened in the box's Thunderbird
      def offers? = !local

      # @return [Puri::Core::Handoff::Offer, nil] what pikuri-thunderbird hands a draft to; nil,
      #   its own, opens Thunderbird
      def handoff = (Handoff::OFFER if offers?)

      # @return [Puri::Core::Head] Desktop's
      LOCAL = new(local: true)

      # @return [Puri::Core::Head] Puri Web's
      REMOTE = new(local: false)
    end
  end
end
