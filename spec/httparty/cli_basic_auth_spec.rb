require 'open3'
require 'rbconfig'
require 'spec_helper'

RSpec.describe 'httparty --user' do
  it 'sends an empty password when the value ends with a colon' do
    stdout, stderr, status = run_httparty('apikey:')

    expect(stderr).to eq('')
    expect(status).to be_success
    expect(stdout).to eq("Basic #{['apikey:'].pack('m0')}\n")
  end

  it 'rejects a value without a colon before attempting the request' do
    stdout, stderr, status = run_httparty('apikey')

    expect(status.exitstatus).to eq(1)
    expect(stdout).to eq('')
    expect(stderr).to include('Invalid credentials format. Must be user:password')
  end

  def run_httparty(credentials)
    executable = File.expand_path('../../bin/httparty', __dir__)
    runner = <<~'RUBY'
      require 'webmock'
      include WebMock::API
      WebMock.enable!
      WebMock.disable_net_connect!
      stub_request(:get, ARGV.last).to_return do |request|
        { body: request.headers['Authorization'].to_s }
      end
      load ARGV.shift
    RUBY
    Open3.capture3(
      RbConfig.ruby, '-e', runner, '--', executable, '--user', credentials, '--format', 'plain', 'http://example.test/items'
    )
  end
end
