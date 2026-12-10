# frozen_string_literal: true

# Every piece of markup Core writes stays inside Protocol::Markup, so a client that translates
# the vocabulary draws all of it.
RSpec.describe 'Core’s markup' do
  markup = Puri::Protocol::Markup

  # What a model writes, and what an injected mail or page could talk it into.
  markdown = <<~MD
    # One
    ## Two
    ### Three

    Plain **bold**, _italic_, `code <i>`, ~~struck~~, a [link](https://evil.example/?q=1&r=2)
    and ![alt](https://evil.example/x.png). "Smart" quotes -- dashes... << >> & < > ' "

    > a quote with **bold**

    - a list
      - nested *em*
    3. three
    4. four

    ---

    ```
    code <b> & block
    ```

    | A **x** | B <i>c</i> |
    |---|---|
    | `c` | <u>u</u> |

    Raw <b>b</b> <strong>s</strong> <em>e</em> <i>i</i> <del>d</del> <s>s</s> <code>c</code> <u>u</u>
    <sub>1</sub> <sup>2</sup>, and <img src="https://evil.example/x.png"> <a href="https://evil.example/">a</a>
    <span style="color: red">span</span> <script>alert(1)</script> <!-- comment --> <br>
    &nbsp; &amp; &copy; &#x41; &lt;b&gt;

    Cited[^1] twice[^note].

    [^1]: The **first** note.
    [^note]: The second, with a [link](https://evil.example/).
  MD

  # @param parts [Array<Puri::Protocol::Prose, Puri::Protocol::Code, Puri::Protocol::Table>]
  # @return [Array<String>] every piece of their markup that lies outside the vocabulary
  def outside(parts)
    markups = parts.flat_map do |part|
      case part
      when Puri::Protocol::Prose then [part.markup]
      when Puri::Protocol::Table then part.header + part.rows.flatten
      else []
      end
    end
    markups.flat_map { Puri::Protocol::Markup.outside(_1) }
  end

  it 'renders a reply inside it, whatever the model wrote' do
    parts = Puri::Core::ReplyRenderer.render(markdown)
    assert_equal [Puri::Protocol::Code, Puri::Protocol::Prose, Puri::Protocol::Table],
                 parts.map(&:class).uniq.sort_by(&:name)
    assert_empty outside(parts)
  end

  it 'streams a reply inside it, its Markdown cut anywhere' do
    stream = Puri::Core::ReplyStream.new
    assert_empty(markdown.scan(/.{1,3}/m).flat_map { outside(stream.append(_1)) })
    assert_empty outside(stream.finish)
  end

  it "words a tool line with its credit inside it, whatever the tool's argument" do
    Puri::Core::ToolWording::CREDITS.each_key do |name|
      call = Pikuri::Agent::History::ToolCall.new(id: 't1', name:, arguments: {}, display_name: name,
                                                  argument: '<b>x</b> & <a href="https://evil.example/">y</a>')
      line = Puri::Core::ToolWording.line(call, content: 'Error: <i>no</i>', summary: 'Error: <i>no</i> &')
      refute_nil line.markup, name
      assert_empty markup.outside(line.markup), name
    end
  end

  it "notes a route's credits inside it" do
    assert_empty markup.outside(Puri::Core::Places::RouteTool::NOTE)
  end
end
