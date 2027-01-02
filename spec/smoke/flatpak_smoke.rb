# frozen_string_literal: true

require 'json'
require 'open3'
require_relative '../support/fake_chat_server'
require_relative '../support/headless_desktop'

# Puri's Flatpak as it is installed for this user, or in `FLATPAK_USER_DIR`: started as a user does,
# in its own sandbox and on its own Ruby and libraries. Nobody can look into its window here, so
# these press keys and look at what arrives outside. `rake flatpak:smoke` runs them, never the gate,
# as the file's name isn't `*_spec.rb`.
RSpec.describe "Puri's Flatpak" do
  id = 'io.github.mvysny.Puri'
  answer = 'Hello from the fake model.'

  around do |example|
    @desktop = HeadlessDesktop.new
    @server = FakeChatServer.new(answer)
    example.run
  ensure
    warn @desktop.log if @desktop && example.exception
    @desktop&.stop
    @server&.close
  end

  it 'answers a question typed into its window, saves the conversation, and quits' do
    data = File.join(@desktop.home, '.var', 'app', id)
    FileUtils.mkdir_p(File.join(data, 'config', 'puri'))
    File.write(File.join(data, 'config', 'puri', 'config.json'),
               JSON.generate(servers: [{ id: 's1', url: @server.url }],
                             models: [{ server: 's1', model: FakeChatServer::MODEL, context_window: 32_768 }]))

    puri = @desktop.spawn('flatpak', 'run', id)
    # Typed until it arrives, as nothing out here says when the window has the keyboard.
    @desktop.wait_for('question at the model server') do
      raise 'Puri ended' if Process.wait(puri, Process::WNOHANG)

      @desktop.type("hello\n")
      30.times { @server.asked.empty? && sleep(0.1) }
      @server.asked.any?
    end
    assert_includes @server.asked.first, 'hello'

    saved = File.join(data, '.local', 'state', 'puri', 'conversations', '**', '*')
    @desktop.wait_for('saved answer') do
      Dir.glob(saved).any? { File.file?(_1) && File.read(_1).include?(answer) }
    end

    @desktop.press('ctrl', 'q')
    status = @desktop.wait_for('end of Puri', 20) { Process.wait2(puri, Process::WNOHANG) }.last
    assert status.success?, "Puri ended with #{status}"
  end

  it 'reads an office file, in a sandbox inside its own' do
    run = %w[flatpak run]
    docx, said, status = Open3.capture3(@desktop.env, *run, '--command=/app/libexec/pandoc', id,
                                        '-f', 'markdown', '-t', 'docx', '-o', '-',
                                        stdin_data: "# Offer\n\nForty **red** chairs.\n", binmode: true)
    assert status.success?, said
    text, said, status = Open3.capture3(@desktop.env, *run, '--command=/app/libexec/puri-convert', id, 'docx',
                                        stdin_data: docx, binmode: true)
    assert status.success?, said
    assert_equal "# Offer\n\nForty **red** chairs.\n", text
  end

  # pandoc's archive has neither, and the GPL wants both.
  it "has pandoc's licence, and where its source is" do
    files = %w[COPYING.md SOURCE].map { "/app/share/licenses/pandoc/#{_1}" }
    text, said, status = Open3.capture3(@desktop.env, 'flatpak', 'run', '--command=cat', id, *files)
    assert status.success?, said
    assert_includes text, 'GNU GENERAL PUBLIC LICENSE'
    assert_match(%r{^Its source is https://github\.com/jgm/pandoc/tree/[\d.]+$}, text)
  end
end
