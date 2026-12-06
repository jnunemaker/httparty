require 'spec_helper'

RSpec.describe 'HTTParty array-like query values' do
  def array_like(*values)
    double(to_ary: values)
  end

  it 'sends array-like query values as repeated parameters' do
    request = stub_request(:get, 'http://example.test/items?tag%5B%5D=new&tag%5B%5D=popular')
    HTTParty.get('http://example.test/items', query: { tag: array_like('new', 'popular') })

    expect(request).to have_been_requested
  end

  it 'preserves the top-level empty-array encoding for converted values' do
    expect(HTTParty::HashConversions.to_params(tag: array_like)).to eq('tag%5B%5D=')
  end

  it 'keeps the nested empty-array encoding' do
    expect(HTTParty::HashConversions.to_params(filters: { tag: array_like })).to eq('')
  end
end
