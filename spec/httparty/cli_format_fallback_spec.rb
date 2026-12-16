require 'open3'
require 'rbconfig'
require 'socket'
require 'spec_helper'

RSpec.describe 'httparty --format xml and csv' do
  let(:executable) { File.expand_path('../../bin/httparty', __dir__) }

  it 'formats a well-formed XML body' do
    stdout, stderr, status = run_httparty('xml', '<a><b>1</b></a>')

    expect(status).to be_success, "CLI failed:\n#{stderr}"
    expect(stdout).to eq("<a>\n  <b>\n    1\n  </b>\n</a>\n")
  end

  it 'prints the response when the body is not well-formed XML' do
    stdout, stderr, status = run_httparty('xml', '<a><b></a>')

    expect(status).to be_success, "CLI failed:\n#{stderr}"
    expect(stderr).to eq('')
    expect(stdout).to start_with('#<HTTParty::Response:0x').and include('<a><b></a>')
  end

  it 'formats a well-formed CSV body' do
    stdout, stderr, status = run_httparty('csv', "a,b\n1,2\n")

    expect(status).to be_success, "CLI failed:\n#{stderr}"
    expect(stdout).to eq(%(["a", "b"]\n["1", "2"]\n))
  end

  it 'prints the response when the body is malformed CSV' do
    stdout, stderr, status = run_httparty('csv', %("a,b\n))

    expect(status).to be_success, "CLI failed:\n#{stderr}"
    expect(stderr).to eq('')
    expect(stdout).to start_with('#<HTTParty::Response:0x')
  end

  it 'prints nothing for a HEAD response, which has no body' do
    server = TCPServer.new('127.0.0.1', 0)
    responder = Thread.new do
      client = server.accept
      while (line = client.gets) && line != "\r\n"; end
      client.write("HTTP/1.1 200 OK\r\nContent-Type: text/csv\r\nContent-Length: 4\r\nConnection: close\r\n\r\n")
      client.close
    end
    url = "http://127.0.0.1:#{server.addr[1]}/items"

    stdout, stderr, status = Open3.capture3(RbConfig.ruby, executable, '--format', 'csv', '--action', 'head', url)

    expect(status).to be_success, "CLI failed:\n#{stderr}"
    expect(stdout).to eq('')
  ensure
    responder&.join(5)
    server&.close
  end

  def run_httparty(format, body)
    runner = <<~'RUBY'
      require 'webmock'
      include WebMock::API
      WebMock.enable!
      WebMock.disable_net_connect!
      stub_request(:get, ARGV.last).to_return(body: ENV.fetch('HTTPARTY_TEST_BODY'))
      load ARGV.shift
    RUBY
    Open3.capture3(
      { 'HTTPARTY_TEST_BODY' => body },
      RbConfig.ruby, '-e', runner, '--', executable, '--format', format, 'http://example.test/items'
    )
  end
end
