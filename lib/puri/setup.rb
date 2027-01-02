# frozen_string_literal: true

module Puri
  # `bin/setup`, the one command that installs Puri and, run again, is its doctor: each check in
  # the install guide's order, a fix for each that needs no sudo once the user says yes, and the
  # rest printed for the user to do. {Backend} gives Puri's own windows the same {Checks}, and the
  # settings.
  #
  #   ✓ The packages from Ubuntu's archive          {Packages}, then stop if any is missing
  #   ✓ Puri's Ruby libraries                       {Bundle}: `bundle install`
  #   ✓ Puri is on your desktop: Super+Alt+Space    {Install}, what `rake install` writes
  #   ✓ The config, ~/.config/puri/config.json      written only when there is none
  #   ✓ The model, unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS, on http://…   {ModelServer}
  #   ✓ Dictation, on http://127.0.0.1:8081         {TranscriptionServer}, once the user has one
  #   ✓ podman, which reads the office files …      {Converter}
  #   ✗ Thunderbird's global search is off: …       its calendars too, printed as where to click
  #   ✓ Your documents, ~/Documents, are indexed    {SearchLocations}, {FileIndex}
  #
  # Two processes: `bin/setup` runs the first two on Ruby's standard library alone, since the
  # gems are one of its fixes, then hands over to {Doctor} under the bundle, which prints the
  # {Checks}. No check writes the config but when it is missing, or runs sudo.
  module Setup
  end
end
