# frozen_string_literal: true

module Puri
  module Desktop
    # Puri's first screen: every {Protocol::Check}, what needs the user first, over a way into the
    # settings and into Puri. {SetupNotice} opens it later, while something needs the user.
    #
    #   window = SetupWindow.new(app, client)
    #   window.on_done { popup.present }
    #   window.present
    #
    # It checks again whenever the user comes back to it, say from Thunderbird's settings.
    class SetupWindow < Adw::ApplicationWindow
      # @return [String]
      ABOUT = 'Every feature is on at first but web search, which needs a key of yours, and dictation, ' \
              'which needs a server of yours: https://puri-ai.de/dictation.html says how to add it. ' \
              'https://puri-ai.de/tools.html says what each sends out of your computer; the settings ' \
              'turn them off.'

      # @return [Puri::Desktop::ChecksRow]
      attr_reader :checks

      # @return [Gtk::Button] into Puri
      attr_reader :done

      # @param app [Adw::Application] whose `settings` action the window offers
      # @param client [Puri::Desktop::SetupClient]
      def initialize(app, client)
        super(app)
        self.title = 'Welcome to Puri'
        self.hide_on_close = true
        set_default_size(640, 640)
        @checks = ChecksRow.new(client)
        @group = Adw::PreferencesGroup.new
        @group.add(@checks)
        self.content = layout
        client.subscribe { |event| update(event) if event.is_a?(Protocol::ChecksChanged) }
        signal_connect('notify::is-active') { client.check if active? }
      end

      # @yieldreturn [void]
      # @return [void]
      def on_done(&listener)
        @on_done = listener
      end

      # @return [String] what is left to do, in a line
      def summary = @group.title

      private

      # @return [Gtk::Widget]
      def layout
        @group.title = 'Checking what Puri needs…'
        about = Adw::PreferencesGroup.new
        text = Gtk::Label.new
        text.markup = Links.markup(ABOUT)
        text.wrap = true
        text.xalign = 0
        text.add_css_class('dim-label')
        about.add(text)
        page = Adw::PreferencesPage.new
        page.add(@group)
        page.add(about)

        settings = Gtk::Button.new(label: 'Settings')
        settings.action_name = 'app.settings'
        @done = Gtk::Button.new(label: 'Open Puri')
        @done.add_css_class('suggested-action')
        @done.signal_connect('clicked') do
          self.visible = false
          @on_done&.call
        end
        buttons = Gtk::Box.new(:horizontal, 12)
        buttons.halign = :center
        %i[top bottom].each { buttons.send(:"margin_#{_1}=", 12) }
        [settings, @done].each do |button|
          button.add_css_class('pill')
          buttons.append(button)
        end

        toolbar = Adw::ToolbarView.new
        toolbar.add_top_bar(Adw::HeaderBar.new)
        toolbar.content = page
        toolbar.add_bottom_bar(buttons)
        toolbar
      end

      # @param event [Puri::Protocol::ChecksChanged]
      # @return [void]
      def update(event)
        todos, others = event.checks.partition { _1.todo? || _1.busy? }
        @checks.checks = todos + others
        @group.title =
          if event.running then 'Checking what Puri needs…'
          elsif todos.empty? then 'Puri is ready'
          else SetupNotice.summary(todos.size)
          end
      end
    end
  end
end
