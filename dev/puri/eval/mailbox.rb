# frozen_string_literal: true

require 'erb'
require 'fileutils'
require 'mail'
require 'yaml'

module Puri
  module Eval
    # The eval's mail and calendar, in a Thunderbird profile that no Thunderbird wrote:
    # thunderbird_desktop's `FakeProfile`, which Puri's tools read as they read a real one.
    #
    #   mailbox = Mailbox.new(facts, documents: '~/Documents', converter: Pikuri::Demo::Converter.shared)
    #   mailbox.write("#{day_dir}/thunderbird")   # => ThunderbirdDesktop::Profile, its `dir` for the config
    #
    # The mails are `mail.yml`'s and {Noise}'s, the events `facts.yml`'s. An attachment that is a
    # document of the demo home is the file built there, so the two can't differ.
    class Mailbox
      # @return [String]
      FILE = File.expand_path('mail.yml', __dir__)

      # @return [String] the HTML of the attachments no document is
      SOURCES = File.expand_path('mail', __dir__)

      # @return [String] the file that says a folder is ours to replace
      MARKER = '.puri-eval'

      # @param facts [Puri::Eval::Facts]
      # @param documents [String] the demo home's documents folder
      # @param converter [#convert] pikuri's `Demo::Converter`: HTML and an extension to bytes
      def initialize(facts, documents:, converter:)
        @facts = facts
        @documents = File.expand_path(documents)
        @converter = converter
        @scenes = YAML.safe_load(facts.render(File.read(FILE))).to_h { [_1.fetch('id'), _1] }
      end

      # @param dir [String] where the profile goes; an earlier one there is replaced
      # @return [ThunderbirdDesktop::Profile]
      # @raise [ArgumentError] when something else is in the folder
      def write(dir)
        marker = File.join(dir, MARKER)
        raise ArgumentError, "#{dir} isn't the eval's mailbox" if Dir.exist?(dir) && !File.exist?(marker)

        FileUtils.rm_rf(dir)
        fake = ThunderbirdDesktop::Testing::FakeProfile.new(dir)
        File.write(marker, '')
        @scenes.each_value { |scene| fake.mail(**mail(scene)) unless scene['folder'] == 'none' }
        Noise.new(@facts).each { |mail| fake.mail(**mail) }
        zone = File.realpath('/etc/localtime')[%r{zoneinfo/(.+)\z}, 1] || 'UTC'
        @facts.events.each { |event| fake.event(**@facts.event(event), repeats: event.to_h['rrule'], tz: zone) }
        fake.profile
      end

      private

      # @param scene [Hash{String => Object}] one of `mail.yml`'s
      # @return [Hash{Symbol => Object}] what `FakeProfile#mail` takes
      def mail(scene)
        day, time = scene.fetch('at')
        { from: @facts.person(scene.fetch('from')), to: people(scene.fetch('to', 'owner')), cc: people(scene['cc']),
          subject: scene.fetch('subject'), body: scene.fetch('body'), date: @facts.at(@facts.date(day), time),
          folder: scene.fetch('folder', 'Inbox'), id: id(scene), attachments: attachments(scene),
          references: Array(scene['reply_to']).map { id(@scenes.fetch(_1)) } }
      end

      # @param keys [String, Array<String>, nil]
      # @return [Array<String>]
      def people(keys) = Array(keys).map { @facts.person(_1) }

      # @param scene [Hash{String => Object}]
      # @return [String] its Message-ID, without the angle brackets
      def id(scene) = "#{scene.fetch('id')}@#{@facts.email(scene.fetch('from')).split('@').last}"

      # @param scene [Hash{String => Object}]
      # @return [Hash{String => String}] file name => bytes
      def attachments(scene)
        files = Array(scene['attachments']).to_h { attachment(_1) }
        return files unless scene['forward']

        forwarded = @scenes.fetch(scene['forward'])
        files.merge("#{forwarded.fetch('subject')}.eml" => eml(**mail(forwarded)))
      end

      # @param spec [Hash{String => Object}]
      # @return [Array(String, String)] its name and its bytes
      def attachment(spec)
        if (path = spec['document'])
          [File.basename(path), File.binread(File.join(@documents, path))]
        elsif (source = spec['source'])
          html = @facts.render(File.read(File.join(SOURCES, "#{source}.html")))
          [spec.fetch('name', source), @converter.convert(html, File.extname(source).delete('.'))]
        elsif spec['invite']
          invite = @facts.invites[spec['invite']]
          ["#{spec['invite']}.ics", ThunderbirdDesktop::IcsEvent.build(**@facts.event(invite))]
        else
          [spec.fetch('name'), spec.fetch('text')]
        end
      end

      # A forwarded mail's source, which `FakeProfile` takes as an attachment's bytes.
      #
      # @return [String]
      def eml(from:, to:, cc:, subject:, body:, date:, id:, attachments:, **)
        mail = ::Mail.new(from:, to:, cc:, subject:, date:, message_id: "<#{id}>", charset: 'UTF-8')
        # As a part: with attachments, `Mail` encodes its parts alone and drops a `body:`.
        mail.text_part = ::Mail::Part.new(content_type: 'text/plain; charset=UTF-8', body:)
        attachments.each { |name, bytes| mail.attachments[name] = bytes }
        mail.encoded
      end
    end
  end
end
