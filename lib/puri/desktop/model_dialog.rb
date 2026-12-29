# frozen_string_literal: true

module Puri
  module Desktop
    # Adds or edits a model: its server, one of the models that server lists, and whether it thinks.
    #
    #   ModelDialog.new(client, settings.servers, nil) { |model| add(model) }.present(window)
    #
    # The list is asked for as the dialog opens, and again when another server is picked. While the
    # server doesn't answer, an edited model can only stay what it was.
    class ModelDialog < EditDialog
      # @return [Adw::ComboRow]
      attr_reader :server_row

      # @return [Adw::ComboRow]
      attr_reader :model_row

      # @return [Adw::SwitchRow]
      attr_reader :thinking_row

      # @return [Gtk::Label] why there are no models to pick
      attr_reader :result

      # @param client [Puri::Desktop::SetupClient]
      # @param servers [Array<Puri::Protocol::ServerSettings>] never empty, but when `model` is given
      # @param model [Puri::Protocol::ModelSettings, nil] nil adds one
      # @yieldparam model [Puri::Protocol::ModelSettings] as edited
      # @yieldreturn [void]
      def initialize(client, servers, model, &on_saved)
        @client = client
        @servers = servers
        @model = model
        @on_saved = on_saved
        @names = []
        @server_row = Adw::ComboRow.new
        @model_row = Adw::ComboRow.new
        # Under the title, where a long name fits. First, as it doesn't show what is picked already.
        [@server_row, @model_row].each { _1.use_subtitle = true }
        @server_row.title = 'Server'
        @server_row.model = Gtk::StringList.new(servers.map { _1.url.to_s })
        @server_row.selected = servers.index { _1.id == model&.server } || 0
        @model_row.title = 'Model'
        @model_row.list_factory = names_factory
        @thinking_row = Adw::SwitchRow.new
        @thinking_row.title = 'Thinking'
        @thinking_row.subtitle = 'Slower, but right more often'
        @thinking_row.active = model.nil? || model.thinking
        @result = Gtk::Label.new
        @result.wrap = true
        @result.wrap_mode = :word_char
        @result.xalign = 0
        @result.margin_top = 12
        super(model ? 'Edit model' : 'Add a model', model ? 'Done' : 'Add', [group])

        @server_row.signal_connect('notify::selected') { ask }
        on_tested(client) { |event| answered(event) if event.server == server }
        ask
      end

      private

      # @return [Adw::PreferencesGroup]
      def group
        group = Adw::PreferencesGroup.new
        [@server_row, @model_row, @thinking_row, @result].each { group.add(_1) }
        group
      end

      # Whole names in the open list: Adwaita's own cuts them short, before the quant that tells two apart.
      #
      # @return [Gtk::SignalListItemFactory]
      def names_factory
        factory = Gtk::SignalListItemFactory.new
        factory.signal_connect('setup') do |_, item|
          item.child = Gtk::Label.new
          item.child.xalign = 0
        end
        factory.signal_connect('bind') { |_, item| item.child.text = item.item.string }
        factory
      end

      # @return [Puri::Protocol::ServerSettings, nil]
      def server = @servers[@server_row.selected]

      # @return [void]
      def ask
        self.names = []
        return unless server

        @result.css_classes = ['dim-label']
        @result.text = 'Asking the server for its models…'
        @client.test_server(server)
      end

      # @param event [Puri::Protocol::ServerTested]
      # @return [void]
      def answered(event)
        self.names = event.models
        @result.css_classes = ['warning']
        @result.text = if event.mistake then "The server has no list of models: #{event.mistake}."
                       elsif event.models.empty? then 'The server has no models.'
                       else ''
                       end
      end

      # @param names [Array<String>] the server's; the edited model comes first on its own server, which
      #   may list it under another name
      # @return [void]
      def names=(names)
        own = @model.model if @model && @model.server == server&.id
        picked = @names[@model_row.selected]
        @names = [own, *names].compact.uniq
        @model_row.model = Gtk::StringList.new(@names)
        @model_row.selected = @names.index(picked) || 0 unless @names.empty?
        save_button.sensitive = !@names.empty?
      end

      # @return [void]
      def save_edit
        picked = { server: server.id, model: @names[@model_row.selected], thinking: @thinking_row.active? }
        @on_saved.call(@model ? @model.pick(**picked) : Protocol::ModelSettings.new(**picked))
      end
    end
  end
end
