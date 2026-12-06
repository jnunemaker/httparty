require 'open3'
require 'rbconfig'
require 'spec_helper'

RSpec.describe 'httparty --format plain' do
  let(:executable) { File.expand_path('../../bin/httparty', __dir__) }

  it 'prints the original JSON body when it contains an array' do
    print_plain('[  "first", "second" ]')
  end

  it 'prints the body even when the response cannot be parsed as JSON' do
    print_plain('this response is plain text')
  end

  it 'prints a newline for a response without a body' do
    print_plain(nil, response_status: 204)
  end

  def print_plain(body, response_status: 200)
    url = 'http://example.test/items'
    runner = <<~'RUBY'
      require 'webmock'
      include WebMock::API
      WebMock.enable!
      WebMock.disable_net_connect!
      stub_request(:get, ARGV.last).to_return(
        status: Integer(ENV.fetch('HTTPARTY_TEST_STATUS')),
        body: ENV['HTTPARTY_TEST_BODY'],
        headers: { 'Content-Type' => 'application/json' }
      )
      load ARGV.shift
    RUBY
    output, error, status = Open3.capture3(
      { 'HTTPARTY_TEST_BODY' => body, 'HTTPARTY_TEST_STATUS' => response_status.to_s },
      RbConfig.ruby, '-e', runner, '--', executable, '--format', 'plain', url
    )

    expect(status).to be_success, "CLI failed:\n#{error}"
    expect(output).to eq("#{body}\n")
  end
end
