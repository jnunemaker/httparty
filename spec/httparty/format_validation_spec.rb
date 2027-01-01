require 'spec_helper'

RSpec.describe HTTParty, 'format and parser validation' do
  it 'leaves format and parser unset when an unsupported format is rejected' do
    client = Class.new { include HTTParty }

    expect { client.format :foobar }.to raise_error(
      HTTParty::UnsupportedFormat,
      "':foobar' Must be one of: csv, html, json, plain, xml"
    )

    expect(client.format).to be_nil
    expect(client.parser).to be_nil
    expect(client.default_options[:format]).to be_nil
    expect(client.default_options[:parser]).to be_nil
  end

  it 'keeps the previous format and still parses responses when a new format is rejected' do
    client = Class.new do
      include HTTParty
      format :json
    end

    expect { client.format :foobar }.to raise_error(HTTParty::UnsupportedFormat)

    expect(client.format).to eq(:json)
    stub_request(:get, 'http://example.test/item').to_return(body: '{"ok":true}')
    expect(client.get('http://example.test/item').parsed_response).to eq('ok' => true)
  end

  it 'keeps the previous parser and still parses responses when an incompatible parser is rejected' do
    client = Class.new do
      include HTTParty
      format :json
    end
    xml_only_parser = Class.new(HTTParty::Parser) do
      const_set(:SupportedFormats, { 'application/xml' => :xml })
    end

    expect { client.parser xml_only_parser }.to raise_error(
      HTTParty::UnsupportedFormat,
      "':json' Must be one of: xml"
    )

    expect(client.parser).to eq(HTTParty::Parser)
    stub_request(:get, 'http://example.test/item').to_return(body: '{"ok":true}')
    expect(client.get('http://example.test/item').parsed_response).to eq('ok' => true)
  end
end
