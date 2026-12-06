require 'open3'
require 'rbconfig'
require 'spec_helper'

RSpec.describe 'httparty --format validation' do
  it 'reports an unknown format before attempting the request' do
    executable = File.expand_path('../../bin/httparty', __dir__)
    runner = <<~'RUBY'
      require 'webmock'
      include WebMock::API
      WebMock.enable!
      WebMock.disable_net_connect!
      stub_request(:get, ARGV.last).to_return(body: 'requested the URL')
      load ARGV.shift
    RUBY
    stdout, stderr, status = Open3.capture3(
      RbConfig.ruby, '-e', runner, '--', executable, '--format', 'jsno', 'http://example.test/items'
    )

    expect(status.exitstatus).to eq(1)
    expect(stdout).to eq('')
    expect(stderr).to include('Unknown format "jsno"', 'plain, csv, json or xml', 'USAGE:')
  end
end
