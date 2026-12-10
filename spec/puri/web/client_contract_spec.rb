# frozen_string_literal: true

# What web/public/js names on the server's side, read as text: no JavaScript runs in this suite.
# An id renamed in index.erb or a route renamed in App leaves both files correct and the page
# without a control, and getElementById just answers null.
RSpec.describe 'the client/server contract' do
  root = Pathname(__dir__).join('../../../web').expand_path
  scripts = Pathname.glob(root / 'public/js/*.js').sort.map(&:read).join("\n")
  page = (root / 'views/index.erb').read

  it 'reaches only for ids the page renders' do
    ids = scripts.scan(/getElementById\('([\w-]+)'\)/).flatten.uniq
    refute_empty ids
    assert_empty(ids.reject { page.include?(%(id="#{_1}")) })
  end

  it 'calls only routes the app answers' do
    paths = scripts.scan(%r{(?:post\('|EventSource\(`\$\{base\})(/[\w/-]*)}).flatten.uniq
    assert_equal %w[/ask /answer /cancel /delete /events].sort, paths.sort
    patterns = Puri::Web::App.routes.values.flatten(1).map(&:first)
    assert_empty(paths.reject { |path| patterns.any? { _1.match(path) } })
  end

  # A root-absolute URL works straight on the port and leaves the mount behind a proxy.
  it 'builds every URL on the path Mount serves it under' do
    assert_empty scripts.scan(%r{(?:fetch\(|EventSource\(|location\.href\s*=\s*|replaceState\([^,]*,[^,]*,\s*)['"`]/})
    assert_includes scripts, 'fetch(`${base}${path}`'
    assert_includes page, 'data-base="<%= request.script_name %>"'
    assert_empty page.scan(%r{(?:href|src)="/})
  end

  it 'reads the frames the feed sends, every one' do
    sent = File.read(File.expand_path('../../../lib/puri/web/feed.rb', __dir__)).scan(/frame\('(\w+)'/).flatten.uniq
    read = scripts.scan(/addEventListener\('(\w+)'/).flatten
    assert_equal sent.sort, (read & sent).sort
  end

  it 'addresses a block as Blocks.div renders it' do
    assert_includes scripts, 'getElementById(`block-${id}`)'
    assert_includes Puri::Web::Blocks.div(Puri::Protocol::UserMessage.new(id: 'b1', text: 'x')),
                    'id="block-b1" data-id="b1"'
  end

  it 'imports only sibling modules that exist' do
    modules = scripts.scan(%r{^import .*? from '\./([\w.-]+)';}).flatten
    refute_empty modules
    assert_empty(modules.reject { (root / 'public/js' / _1).exist? })
  end
end
