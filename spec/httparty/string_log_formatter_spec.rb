require 'json'
require 'logger'
require 'spec_helper'
require 'stringio'

RSpec.describe 'HTTParty log formatter names' do
  it 'selects a built-in formatter given its name as a string' do
    expect(HTTParty::Logger.build(Logger.new(StringIO.new), nil, 'logstash')).
      to be_an_instance_of(HTTParty::Logger::LogstashFormatter)
  end

  it 'writes structured output when a request is configured with a string format' do
    output = StringIO.new
    logger = Logger.new(output)
    logger.formatter = ->(_severity, _time, _name, message) { message }
    stub_request(:get, 'http://example.test/items').to_return(body: 'items')
    HTTParty.get('http://example.test/items', logger: logger, log_format: 'logstash')

    expect(JSON.parse(output.string)).to include('http_method' => 'GET', 'response_code' => 200)
  end

  it 'keeps the default formatter for unrecognized strings' do
    expect(HTTParty::Logger.build(Logger.new(StringIO.new), nil, 'unknown')).
      to be_an_instance_of(HTTParty::Logger::ApacheFormatter)
  end
end
