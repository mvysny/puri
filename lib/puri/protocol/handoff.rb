# frozen_string_literal: true

module Puri
  module Protocol
    # Transcript block: a draft the agent made, offered to the user's device as a button, which
    # opens it in the device's own mail or calendar app; the user sends or adds it there. Only a
    # head that isn't at the box gets one, Puri Web's; Desktop's opens the draft in Thunderbird
    # at once. Core words the title from the URI, never the model, so the button says what a tap
    # opens.
    #
    #   Handoff.new(id: 'b6', title: 'Reply to mira@lumo.example: “Re: Plans”',
    #               uri: 'mailto:mira@lumo.example?subject=Re%3A%20Plans&body=Thursday%20works.…')
    #   Handoff.new(id: 'b7', title: 'Add “Dentist”: Mon 20 Jul 2026, 14:00–15:00',
    #               uri: 'puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00%2B03%3A00')
    #
    # The URIs, every value percent-encoded (RFC 3986):
    #
    # - `mailto:` (RFC 6068): the recipients comma-separated, then `cc`, `bcc`, `subject` and
    #   `body`, plain text. A reply adds `In-Reply-To` and `References`, Message-IDs in angle
    #   brackets, and `from`, the address it should leave from, which a phone's Mail may ignore.
    # - `puri:event`, which no standard URI adds: `title`; `start`, ISO 8601 with its offset;
    #   `end`, the same, or omitted for an hour after `start`; `all_day=true` makes both dates,
    #   `end` the last day, omitted for one; `location`, `description`. A head opens it as the
    #   `.ics` {Backend#event_file} writes.
    #
    # @!attribute [r] id
    #   @return [String] unique within its conversation
    # @!attribute [r] uri
    #   @return [String] what a tap opens, one of the URIs above
    # @!attribute [r] title
    #   @return [String] plain text, the action as the user reads it, every recipient spelled out
    class Handoff < Data.define(:id, :uri, :title)
      include Block
    end
  end
end
