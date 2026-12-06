require 'json'
require 'open3'
require 'rbconfig'
require 'spec_helper'

RSpec.describe 'httparty --format validation' do
  it 'reports an unknown format before attempting the request' do
    stdout, stderr, status = run_httparty('jsno')

    expect(status.exitstatus).to eq(1)
    expect(stdout).to eq('')
    expect(stderr).to include('Unknown format "jsno"', 'plain, csv, json or xml', 'USAGE:')
  end

  it 'accepts valid format names with different casing' do
    stdout, _stderr, status = run_httparty('JSON')

    expect(status).to be_success
    expect(JSON.parse(stdout)).to eq('item' => 'example')
  end

  def run_httparty(format)
    executable = File.expand_path('../../bin/httparty', __dir__)
    runner = <<~'RUBY'
      require 'webmock'
      include WebMock::API
      WebMock.enable!
      WebMock.disable_net_connect!
      stub_request(:get, ARGV.last).to_return(
        body: '{"item":"example"}',
        headers: { 'Content-Type' => 'application/json' }
      )
      load ARGV.shift
    RUBY
    Open3.capture3(
      RbConfig.ruby, '-e', runner, '--', executable, '--format', format, 'http://example.test/items'
    )
  end
end
