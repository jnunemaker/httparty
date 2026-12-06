require 'spec_helper'

RSpec.describe HTTParty::Response, 'keyword forwarding' do
  it 'forwards positional arguments, keywords, and a block to the parsed object' do
    view = Object.new
    def view.render(text, suffix:)
      yield "#{text}#{suffix}"
    end
    allow_parser = ->(_body, _format) { view }
    stub_request(:get, 'http://example.test/view').to_return(body: 'view')
    response = HTTParty.get('http://example.test/view', parser: allow_parser)

    expect(response.render('item', suffix: '!') { |text| text.upcase }).to eq('ITEM!')
  end

  it 'preserves a positional hash when the parsed object expects one' do
    stub_request(:get, 'http://example.test/list').to_return(
      body: '["item"]', headers: { 'Content-Type' => 'application/json' }
    )
    response = HTTParty.get('http://example.test/list')

    expect(response.fetch(2, { 'key' => 'value' })).to eq('key' => 'value')
  end
end
