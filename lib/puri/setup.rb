# frozen_string_literal: true

module Puri
  # What Puri needs on the user's computer, for its own windows: {Backend} runs the {Checks}, each with what
  # to do about it, and has the settings. Beside them a Flatpak's {GlobalShortcut}, its look for newer
  # {Releases}, and {Install}, which puts a checkout on the developer's desktop (`rake install`).
  #
  #   ✓ Super+Alt+Space opens Puri …                {GlobalShortcut}, in a Flatpak
  #   ✓ The model, unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS, on http://…   {ModelServer}
  #   ✓ Dictation, on http://127.0.0.1:8081         {TranscriptionServer}, once the user has one
  #   ✗ Thunderbird's global search is off: …       its calendars too, with where to click
  #   ✓ Your documents, ~/Documents, are indexed    {SearchLocations}, {FileIndex}
  module Setup
  end
end
