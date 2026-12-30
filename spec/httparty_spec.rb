require_relative 'spec_helper'
require 'set'

RSpec.describe HTTParty do
  before(:each) do
    @klass = Class.new
    @klass.instance_eval { include HTTParty }
  end

  describe "pem" do
    it 'should set the pem content' do
      @klass.pem 'PEM-CONTENT'
      expect(@klass.default_options[:pem]).to eq('PEM-CONTENT')
    end

    it "should set the password to nil if it's not provided" do
      @klass.pem 'PEM-CONTENT'
      expect(@klass.default_options[:pem_password]).to be_nil
    end

    it 'should set the password' do
      @klass.pem 'PEM-CONTENT', 'PASSWORD'
      expect(@klass.default_options[:pem_password]).to eq('PASSWORD')
    end
  end

  describe "pkcs12" do
    it 'should set the p12 content' do
      @klass.pkcs12 'P12-CONTENT', 'PASSWORD'
      expect(@klass.default_options[:p12]).to eq('P12-CONTENT')
    end

    it 'should set the password' do
      @klass.pkcs12 'P12-CONTENT', 'PASSWORD'
      expect(@klass.default_options[:p12_password]).to eq('PASSWORD')
    end
  end

  describe "verify_callback" do
    it "sets the verify_callback option" do
      callback = ->(preverify_ok, _store_context) { preverify_ok }
      @klass.verify_callback callback
      expect(@klass.default_options[:verify_callback]).to be(callback)
    end
  end

  describe "extra_chain_cert" do
    it 'turns the extra_chain_cert option on when called without an argument' do
      @klass.extra_chain_cert
      expect(@klass.default_options[:extra_chain_cert]).to eq(true)
    end

    it 'can turn it back off' do
      @klass.extra_chain_cert false
      expect(@klass.default_options[:extra_chain_cert]).to eq(false)
    end
  end

  describe 'ssl_version' do
    it 'should set the ssl_version content' do
      @klass.ssl_version :SSLv3
      expect(@klass.default_options[:ssl_version]).to eq(:SSLv3)
    end
  end

  describe 'ciphers' do
    it 'should set the ciphers content' do
      expect(@klass.default_options[:ciphers]).to be_nil
      @klass.ciphers 'RC4-SHA'
      expect(@klass.default_options[:ciphers]).to eq('RC4-SHA')
    end
  end

  describe 'http_proxy' do
    it 'should set the address' do
      @klass.http_proxy 'proxy.foo.com', 80
      options = @klass.default_options
      expect(options[:http_proxyaddr]).to eq('proxy.foo.com')
      expect(options[:http_proxyport]).to eq(80)
    end

    it 'should set the proxy user and pass when they are provided' do
      @klass.http_proxy 'proxy.foo.com', 80, 'user', 'pass'
      options = @klass.default_options
      expect(options[:http_proxyuser]).to eq('user')
      expect(options[:http_proxypass]).to eq('pass')
    end
  end

  describe "base uri" do
    before(:each) do
      @klass.base_uri('api.foo.com/v1')
    end

    it "should have reader" do
      expect(@klass.base_uri).to eq('http://api.foo.com/v1')
    end

    it 'should have writer' do
      @klass.base_uri('http://api.foobar.com')
      expect(@klass.base_uri).to eq('http://api.foobar.com')
    end

    it 'should not modify the parameter during assignment' do
      uri = 'http://api.foobar.com'
      @klass.base_uri(uri)
      expect(uri).to eq('http://api.foobar.com')
    end
  end

  describe ".disable_rails_query_string_format" do
    it "sets the query string normalizer to HTTParty::Request::NON_RAILS_QUERY_STRING_NORMALIZER" do
      @klass.disable_rails_query_string_format
      expect(@klass.default_options[:query_string_normalizer]).to eq(HTTParty::Request::NON_RAILS_QUERY_STRING_NORMALIZER)
    end
  end

  describe ".normalize_base_uri" do
    it "should add http if not present for non ssl requests" do
      uri = HTTParty.normalize_base_uri('api.foobar.com')
      expect(uri).to eq('http://api.foobar.com')
    end

    it "should add https if not present for ssl requests" do
      uri = HTTParty.normalize_base_uri('api.foo.com/v1:443')
      expect(uri).to eq('https://api.foo.com/v1:443')
    end

    it "should not remove https for ssl requests" do
      uri = HTTParty.normalize_base_uri('https://api.foo.com/v1:443')
      expect(uri).to eq('https://api.foo.com/v1:443')
    end

    it 'should not modify the parameter' do
      uri = 'http://api.foobar.com'
      HTTParty.normalize_base_uri(uri)
      expect(uri).to eq('http://api.foobar.com')
    end

    it "should not treat uri's with a port of 4430 as ssl" do
      uri = HTTParty.normalize_base_uri('http://api.foo.com:4430/v1')
      expect(uri).to eq('http://api.foo.com:4430/v1')
    end
  end

  describe "headers" do
    def expect_headers(header = {})
      expect(HTTParty::Request).to receive(:new) \
        .with(anything, anything, hash_including({ headers: header })) \
        .and_return(double("mock response", perform: nil))
    end

    it "does not modify default_options when no arguments are passed" do
      @klass.headers
      expect(@klass.default_options[:headers]).to eq(nil)
    end

    it "should default to empty hash" do
      expect(@klass.headers).to eq({})
    end

    it "should be able to be updated" do
      init_headers = {foo: 'bar', baz: 'spax'}
      @klass.headers init_headers
      expect(@klass.headers).to eq(init_headers)
    end

    it "should be able to accept block as header value" do
      init_headers = {'foo' => lambda {'bar'}}
      @klass.headers init_headers

      stub_request(:get, "http://example.com/").with(headers: {'foo' => 'bar', 'baz' => 'spax'})

      @klass.get('http://example.com/', headers: {'baz' => -> {'spax'}})
      expect(@klass.headers).to eq(init_headers)
    end

    it "sends one-off headers from an object that responds to #to_hash" do
      request_headers = double(to_hash: { 'X-Token' => 'abc' })

      stub_request(:get, "http://example.com/").with(headers: { 'X-Token' => 'abc' })

      @klass.get('http://example.com/', headers: request_headers)
    end

    it "should pass options as argument to header block value" do
      init_headers = { 'foo' => lambda { |options| options[:body] } }
      @klass.headers init_headers

      stub_request(:get, "http://example.com/").with(body: 'bar',  headers: { 'foo' => 'bar', 'baz' => 'rab' })

      @klass.get('http://example.com/', body: 'bar',headers: { 'baz' => -> (options){ options[:body].reverse } })
      expect(@klass.headers).to eq(init_headers)
    end

    it "uses the class headers when sending a request" do
      expect_headers('foo' => 'bar')
      @klass.headers(foo: 'bar')
      @klass.get('')
    end

    it "merges class headers with request headers" do
      expect_headers('baz' => 'spax', 'foo' => 'bar')
      @klass.headers(foo: 'bar')
      @klass.get('', headers: {baz: 'spax'})
    end

    it 'overrides class headers with request headers' do
      expect_headers('baz' => 'spax', 'foo' => 'baz')
      @klass.headers(foo: 'bar')
      @klass.get('', headers: {baz: 'spax', foo: 'baz'})
    end

    context "with cookies" do
      it 'utilizes the class-level cookies' do
        expect_headers('foo' => 'bar', 'cookie' => 'type=snickerdoodle')
        @klass.headers(foo: 'bar')
        @klass.cookies(type: 'snickerdoodle')
        @klass.get('')
      end

      it 'adds cookies to the headers' do
        expect_headers('foo' => 'bar', 'cookie' => 'type=snickerdoodle')
        @klass.headers(foo: 'bar')
        @klass.get('', cookies: {type: 'snickerdoodle'})
      end

      it 'doesnt modify default headers' do
        expect(@klass.headers).to eq({})
        expect_headers('cookie' => 'type=snickerdoodle')
        @klass.get('', cookies: {type: 'snickerdoodle'})
        expect(@klass.headers).to eq({})
      end

      it 'adds optional cookies to the optional headers' do
        expect_headers('baz' => 'spax', 'cookie' => 'type=snickerdoodle')
        @klass.get('', cookies: {type: 'snickerdoodle'}, headers: {baz: 'spax'})
      end
    end

    context 'when posting file' do
      let(:boundary) { '------------------------c772861a5109d5ef' }
      let(:headers) do
        { 'Content-Type'=>"multipart/form-data; boundary=#{boundary}" }
      end

      before do
        expect(HTTParty::Request::MultipartBoundary).to receive(:generate).and_return(boundary)
      end

      it 'changes content-type headers to multipart/form-data' do
        stub_request(:post, "http://example.com/").with(headers: headers)

        @klass.post('http://example.com', body: { file: File.open('spec/fixtures/tiny.gif')})
      end
    end

    context 'when headers passed as symbols' do
      it 'converts them to string' do
        expect_headers('foo' => 'application/json', 'bar' => 'example')
        headers = { foo: 'application/json', bar: 'example' }
        @klass.post('http://example.com', headers: headers)
      end

      it 'converts default headers to string' do
        expect_headers('foo' => 'application/json', 'bar' => 'example')

        @klass.headers(foo: 'application/json')
        @klass.post('http://example.com', headers: { bar: 'example' })
      end
    end
  end

  describe "cookies" do
    def expect_cookie_header(s)
      expect(HTTParty::Request).to receive(:new) \
        .with(anything, anything, hash_including({ headers: { "cookie" => s } })) \
        .and_return(double("mock response", perform: nil))
    end

    it "should not be in the headers by default" do
      allow(HTTParty::Request).to receive(:new).and_return(double(nil, perform: nil))
      @klass.get("")
      expect(@klass.headers.keys).not_to include("cookie")
    end

    it "should raise an ArgumentError if passed a non-Hash" do
      expect do
        @klass.cookies("nonsense")
      end.to raise_error(ArgumentError)
    end

    it "accepts an object that responds to #to_hash at the class level" do
      @klass.cookies(double(to_hash: { type: "snickerdoodle" }))

      expect_cookie_header "type=snickerdoodle"
      @klass.get("")
    end

    it "should allow a cookie to be specified with a one-off request" do
      expect_cookie_header "type=snickerdoodle"
      @klass.get("", cookies: { type: "snickerdoodle" })
    end

    describe "when a cookie is set at the class level" do
      before(:each) do
        @klass.cookies({ type: "snickerdoodle" })
      end

      it "should include that cookie in the request" do
        expect_cookie_header "type=snickerdoodle"
        @klass.get("")
      end

      it "should pass the proper cookies when requested multiple times" do
        2.times do
          expect_cookie_header "type=snickerdoodle"
          @klass.get("")
        end
      end

      it "should allow the class defaults to be overridden" do
        expect_cookie_header "type=chocolate_chip"

        @klass.get("", cookies: { type: "chocolate_chip" })
      end
    end

    describe "in a class with multiple methods that use different cookies" do
      before(:each) do
        @klass.instance_eval do
          def first_method
            get("first_method", cookies: { first_method_cookie: "foo" })
          end

          def second_method
            get("second_method", cookies: { second_method_cookie: "foo" })
          end
        end
      end

      it "should not allow cookies used in one method to carry over into other methods" do
        expect_cookie_header "first_method_cookie=foo"
        @klass.first_method

        expect_cookie_header "second_method_cookie=foo"
        @klass.second_method
      end
    end
  end

  describe "default params" do
    it "should default to empty hash" do
      expect(@klass.default_params).to eq({})
    end

    it "should be able to be updated" do
      new_defaults = {foo: 'bar', baz: 'spax'}
      @klass.default_params new_defaults
      expect(@klass.default_params).to eq(new_defaults)
    end
  end

  describe "default timeout" do
    it "should default to nil" do
      expect(@klass.default_options[:timeout]).to eq(nil)
    end

    it "should support updating" do
      @klass.default_timeout 10
      expect(@klass.default_options[:timeout]).to eq(10)
    end

    it "should support floats" do
      @klass.default_timeout 0.5
      expect(@klass.default_options[:timeout]).to eq(0.5)
    end

    it "should raise an exception if unsupported type provided" do
      expect { @klass.default_timeout "0.5" }.to raise_error ArgumentError
    end
  end

  describe "debug_output" do
    it "stores the given stream as a default_option" do
      @klass.debug_output $stdout
      expect(@klass.default_options[:debug_output]).to eq($stdout)
    end

    it "stores the $stderr stream by default" do
      @klass.debug_output
      expect(@klass.default_options[:debug_output]).to eq($stderr)
    end
  end

  describe "basic http authentication" do
    it "should work" do
      @klass.basic_auth 'foobar', 'secret'
      expect(@klass.default_options[:basic_auth]).to eq({username: 'foobar', password: 'secret'})
    end
  end

  describe "digest http authentication" do
    it "should work" do
      @klass.digest_auth 'foobar', 'secret'
      expect(@klass.default_options[:digest_auth]).to eq({username: 'foobar', password: 'secret'})
    end
  end

  describe "parser" do
    class CustomParser
      def self.parse(body)
        {sexy: true}
      end
    end

    let(:parser) do
      proc { |data, format| CustomParser.parse(data) }
    end

    it "should set parser options" do
      @klass.parser parser
      expect(@klass.default_options[:parser]).to eq(parser)
    end

    it "should be able parse response with custom parser" do
      @klass.parser parser
      stub_request(:get, 'http://twitter.com/statuses/public_timeline.xml')
        .to_return(body: 'tweets')
      custom_parsed_response = @klass.get('http://twitter.com/statuses/public_timeline.xml')
      expect(custom_parsed_response[:sexy]).to eq(true)
    end

    it "raises UnsupportedFormat when the parser cannot handle the format" do
      @klass.format :json

      parser_class = Class.new(HTTParty::Parser)
      parser_class::SupportedFormats = {}

      expect do
        @klass.parser parser_class
      end.to raise_error(HTTParty::UnsupportedFormat)
    end

    it 'does not validate format whe custom parser is a proc' do
      expect do
        @klass.format :json
        @klass.parser lambda {|body, format|}
      end.to_not raise_error
    end
  end

  describe "uri_adapter" do
    context 'with Addressable::URI' do
      before do
        @klass.uri_adapter(Addressable::URI)
      end

      it 'handles international domains' do
        uri = 'http://xn--bcher-kva.example/'
        stub_request(:get, uri).to_return(body: 'stuff')

        response = @klass.get('http://bücher.example')
        expect(response.parsed_response).to eq('stuff')
        expect(response.request.uri.to_s).to eq(uri)
      end
    end

    context 'with custom URI Adaptor' do
      require 'forwardable'
      class CustomURIAdaptor
        extend Forwardable
        def_delegators :@uri, :userinfo, :relative?, :query, :query=, :scheme, :path, :host, :port

        def initialize(uri)
          @uri = uri
        end

        def self.parse(uri)
          new(URI.parse(uri))
        end

        def normalize
          self
        end
      end

      let(:uri_adapter) { CustomURIAdaptor }

      it "should set the uri_adapter" do
        @klass.uri_adapter uri_adapter
        expect(@klass.default_options[:uri_adapter]).to be uri_adapter
      end

      it "should raise an ArgumentError if uri_adapter doesn't implement parse method" do
        expect do
          @klass.uri_adapter double()
        end.to raise_error(ArgumentError)
      end


      it "should process a request with a uri instance parsed from the uri_adapter" do
        uri = 'http://foo.com/bar'
        stub_request(:get, uri).to_return(body: 'stuff')
        @klass.uri_adapter uri_adapter
        expect(@klass.get(uri).parsed_response).to eq('stuff')
      end
    end
  end

  describe "logger" do
    let(:logger) { double('Logger') }

    it "should set the logger with the default level and format" do
      @klass.logger logger
      expect(@klass.default_options).to include(logger: logger, log_level: :info, log_format: :apache)
    end

    it "should set the level and format when provided" do
      @klass.logger logger, :debug, :curl
      expect(@klass.default_options).to include(logger: logger, log_level: :debug, log_format: :curl)
    end
  end

  [:open_timeout, :read_timeout, :write_timeout, :continue_timeout].each do |timeout|
    describe timeout.to_s do
      it "should set the value" do
        @klass.public_send(timeout, 2.5)
        expect(@klass.default_options[timeout]).to eq(2.5)
      end

      it "should raise when the value is not a number" do
        expect { @klass.public_send(timeout, "5") }.to raise_error(ArgumentError, "#{timeout} must be an integer or float")
      end

      it "should reach the Net::HTTP connection" do
        @klass.public_send(timeout, 7)
        connection = HTTParty::ConnectionAdapter.call(URI("http://example.com"), @klass.default_options)
        expect(connection.public_send(timeout)).to eq(7)
      end
    end
  end

  describe "skip_decompression" do
    it "should default to true" do
      @klass.skip_decompression
      expect(@klass.default_options[:skip_decompression]).to be true
    end

    it "should coerce the value to a boolean" do
      @klass.skip_decompression nil
      expect(@klass.default_options[:skip_decompression]).to be false
    end
  end

  describe "ssl_ca_file" do
    it "should set the path" do
      @klass.ssl_ca_file "/certs/ca.pem"
      expect(@klass.default_options[:ssl_ca_file]).to eq("/certs/ca.pem")
    end
  end

  describe "ssl_ca_path" do
    it "should set the path" do
      @klass.ssl_ca_path "/certs"
      expect(@klass.default_options[:ssl_ca_path]).to eq("/certs")
    end
  end

  describe "connection_adapter" do
    let(:uri) { 'http://google.com/api.json' }
    let(:connection_adapter) { double('CustomConnectionAdapter') }

    it "should return the connection_adapter when called without one" do
      @klass.connection_adapter connection_adapter
      expect(@klass.connection_adapter).to be connection_adapter
    end

    it "should set the connection_adapter" do
      @klass.connection_adapter connection_adapter
      expect(@klass.default_options[:connection_adapter]).to be connection_adapter
    end

    it "should set the connection_adapter_options when provided" do
      options = {foo: :bar}
      @klass.connection_adapter connection_adapter, options
      expect(@klass.default_options[:connection_adapter_options]).to be options
    end

    it "should not set the connection_adapter_options when not provided" do
      @klass.connection_adapter connection_adapter
      expect(@klass.default_options[:connection_adapter_options]).to be_nil
    end

    it "should process a request with a connection from the adapter" do
      connection_adapter_options = {foo: :bar}
      expect(connection_adapter).to receive(:call) { |u, o|
        expect(o[:connection_adapter_options]).to eq(connection_adapter_options)
        HTTParty::ConnectionAdapter.call(u, o)
      }.with(URI.parse(uri), kind_of(Hash))
      stub_request(:get, uri).to_return(body: 'stuff')
      @klass.connection_adapter connection_adapter, connection_adapter_options
      expect(@klass.get(uri).parsed_response).to eq('stuff')
    end
  end

  describe "format" do
    it "should allow xml" do
      @klass.format :xml
      expect(@klass.default_options[:format]).to eq(:xml)
    end

    it "should allow csv" do
      @klass.format :csv
      expect(@klass.default_options[:format]).to eq(:csv)
    end

    it "should allow json" do
      @klass.format :json
      expect(@klass.default_options[:format]).to eq(:json)
    end

    it "should allow plain" do
      @klass.format :plain
      expect(@klass.default_options[:format]).to eq(:plain)
    end

    it 'should not allow funky format' do
      expect do
        @klass.format :foobar
      end.to raise_error(HTTParty::UnsupportedFormat)
    end

    it 'should only print each format once with an exception' do
      expect do
        @klass.format :foobar
      end.to raise_error(HTTParty::UnsupportedFormat, "':foobar' Must be one of: csv, html, json, plain, xml")
    end

    it 'sets the default parser' do
      expect(@klass.default_options[:parser]).to be_nil
      @klass.format :json
      expect(@klass.default_options[:parser]).to eq(HTTParty::Parser)
    end

    it 'does not reset parser to the default parser' do
      my_parser = lambda {}
      @klass.parser my_parser
      @klass.format :json
      expect(@klass.parser).to eq(my_parser)
    end
  end

  describe "#no_follow" do
    it "sets no_follow to false by default" do
      @klass.no_follow
      expect(@klass.default_options[:no_follow]).to be_falsey
    end

    it "sets the no_follow option to true" do
      @klass.no_follow true
      expect(@klass.default_options[:no_follow]).to be_truthy
    end
  end

  describe "#maintain_method_across_redirects" do
    it "sets maintain_method_across_redirects to true by default" do
      @klass.maintain_method_across_redirects
      expect(@klass.default_options[:maintain_method_across_redirects]).to be_truthy
    end

    it "sets the maintain_method_across_redirects option to false" do
      @klass.maintain_method_across_redirects false
      expect(@klass.default_options[:maintain_method_across_redirects]).to be_falsey
    end
  end

  describe "#resend_on_redirect" do
    it "sets resend_on_redirect to true by default" do
      @klass.resend_on_redirect
      expect(@klass.default_options[:resend_on_redirect]).to be_truthy
    end

    it "sets resend_on_redirect option to false" do
      @klass.resend_on_redirect false
      expect(@klass.default_options[:resend_on_redirect]).to be_falsey
    end
  end

  describe ".follow_redirects" do
    it "sets follow redirects to true by default" do
      @klass.follow_redirects
      expect(@klass.default_options[:follow_redirects]).to be_truthy
    end

    it "sets the follow_redirects option to false" do
      @klass.follow_redirects false
      expect(@klass.default_options[:follow_redirects]).to be_falsey
    end
  end

  describe ".query_string_normalizer" do
    it "sets the query_string_normalizer option" do
      normalizer = proc {}
      @klass.query_string_normalizer normalizer
      expect(@klass.default_options[:query_string_normalizer]).to eq(normalizer)
    end
  end

  describe ".raise_on" do
    context 'when parameters is an array' do
      it 'sets raise_on option' do
        @klass.raise_on [500, 404]
        expect(@klass.default_options[:raise_on]).to contain_exactly(404, 500)
      end
    end

    context 'when parameters is a fixnum' do
      it 'sets raise_on option' do
        @klass.raise_on 404
        expect(@klass.default_options[:raise_on]).to contain_exactly(404)
      end
    end

    context 'when parameters is a range' do
      it 'sets raise_on option without expanding the range' do
        @klass.raise_on 400..499
        expect(@klass.default_options[:raise_on]).to contain_exactly(400..499)
      end
    end

    context 'when parameters is an array containing a range' do
      it 'sets raise_on option without expanding the range' do
        @klass.raise_on [404, 500...600]
        expect(@klass.default_options[:raise_on]).to contain_exactly(404, 500...600)
      end
    end

    context 'when parameters can be converted to an array' do
      it 'preserves the existing conversion behavior' do
        @klass.raise_on Set[404, 500]
        expect(@klass.default_options[:raise_on]).to contain_exactly(404, 500)
      end
    end
  end

  describe "with explicit override of automatic redirect handling" do
    before do
      @request = HTTParty::Request.new(Net::HTTP::Get, 'http://api.foo.com/v1', format: :xml, no_follow: true)
      @redirect = stub_response 'first redirect', 302
      @redirect['location'] = 'http://foo.com/bar'
      allow(HTTParty::Request).to receive_messages(new: @request)
    end

    it "should fail with redirected GET" do
      expect do
        @error = @klass.get('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected POST" do
      expect do
        @klass.post('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected PATCH" do
      expect do
        @klass.patch('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected DELETE" do
      expect do
        @klass.delete('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected MOVE" do
      expect do
        @klass.move('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected COPY" do
      expect do
        @klass.copy('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected PUT" do
      expect do
        @klass.put('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected HEAD" do
      expect do
        @klass.head('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected OPTIONS" do
      expect do
        @klass.options('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end

    it "should fail with redirected MKCOL" do
      expect do
        @klass.mkcol('/foo', no_follow: true)
      end.to raise_error(HTTParty::RedirectionTooDeep) {|e| expect(e.response.body).to eq('first redirect')}
    end
  end

  describe "WebDAV lock requests" do
    it "sends LOCK with #lock" do
      stub_request(:lock, "http://example.com/doc").to_return(body: "locked")
      expect(@klass.lock("http://example.com/doc").body).to eq("locked")
    end

    it "sends UNLOCK with #unlock" do
      stub_request(:unlock, "http://example.com/doc").to_return(status: 204)
      expect(@klass.unlock("http://example.com/doc").code).to eq(204)
    end
  end

  describe "#head" do
    before do
      @klass.base_uri 'http://example.com'
      stub_request(:head, 'http://example.com/foo').to_return(status: 302, headers: { 'Location' => 'http://example.com/bar' })
    end

    it "keeps the method across redirects if unspecified" do
      followed = stub_request(:head, 'http://example.com/bar')
      @klass.head('/foo')
      expect(followed).to have_been_requested
    end

    it "lets the caller turn that off" do
      followed = stub_request(:get, 'http://example.com/bar')
      @klass.head('/foo', maintain_method_across_redirects: false)
      expect(followed).to have_been_requested
    end

    context "after a 303" do
      before do
        stub_request(:head, 'http://example.com/see-other').to_return(status: 303, headers: { 'Location' => 'http://example.com/bar' })
      end

      it "keeps the method" do
        followed = stub_request(:head, 'http://example.com/bar')
        @klass.head('/see-other')
        expect(followed).to have_been_requested
      end

      it "follows with GET when the caller turns that off" do
        followed = stub_request(:get, 'http://example.com/bar')
        @klass.head('/see-other', maintain_method_across_redirects: false)
        expect(followed).to have_been_requested
      end
    end

    it "leaves the caller's options hash alone" do
      stub_request(:head, 'http://example.com/bar')
      options = { timeout: 5 }
      @klass.head('/foo', options)
      expect(options).to eq(timeout: 5)
    end
  end

  describe "with multiple class definitions" do
    before(:each) do
      @klass.instance_eval do
        base_uri "http://first.com"
        default_params one: 1
      end

      @additional_klass = Class.new
      @additional_klass.instance_eval do
        include HTTParty
        base_uri "http://second.com"
        default_params two: 2
      end
    end

    it "should not run over each others options" do
      expect(@klass.default_options).to eq({ base_uri: 'http://first.com', default_params: { one: 1 } })
      expect(@additional_klass.default_options).to eq({ base_uri: 'http://second.com', default_params: { two: 2 } })
    end
  end

  describe "two child classes inheriting from one parent" do
    before(:each) do
      @parent = Class.new do
        include HTTParty
        def self.name
          "Parent"
        end
      end

      @child1 = Class.new(@parent)
      @child2 = Class.new(@parent)
    end

    it "does not modify each others inherited attributes" do
      @child1.default_params joe: "alive"
      @child2.default_params joe: "dead"

      expect(@child1.default_options).to eq({ default_params: {joe: "alive"} })
      expect(@child2.default_options).to eq({ default_params: {joe: "dead"} })

      expect(@parent.default_options).to eq({ })
    end

    it "inherits default_options from the superclass" do
      @parent.basic_auth 'user', 'password'
      expect(@child1.default_options).to eq({basic_auth: {username: 'user', password: 'password'}})
      @child1.basic_auth 'u', 'p' # modifying child1 has no effect on child2
      expect(@child2.default_options).to eq({basic_auth: {username: 'user', password: 'password'}})
    end

    it "doesn't modify the parent's default options" do
      @parent.basic_auth 'user', 'password'

      @child1.basic_auth 'u', 'p'
      expect(@child1.default_options).to eq({basic_auth: {username: 'u', password: 'p'}})

      @child1.basic_auth 'email', 'token'
      expect(@child1.default_options).to eq({basic_auth: {username: 'email', password: 'token'}})

      expect(@parent.default_options).to eq({basic_auth: {username: 'user', password: 'password'}})
    end

    it "doesn't modify hashes in the parent's default options" do
      @parent.headers 'Accept' => 'application/json'
      @child1.headers 'Accept' => 'application/xml'

      expect(@parent.default_options[:headers]).to eq({'Accept' => 'application/json'})
      expect(@child1.default_options[:headers]).to eq({'Accept' => 'application/xml'})
    end

    it "works with lambda values" do
      @child1.default_options[:imaginary_option] = lambda { "This is a new lambda "}
      expect(@child1.default_options[:imaginary_option]).to be_a Proc
    end

    it 'should dup the proc on the child class' do
      imaginary_option = lambda { 2 * 3.14 }
      @parent.default_options[:imaginary_option] = imaginary_option
      expect(@parent.default_options[:imaginary_option].call).to eq(imaginary_option.call)
      @child1.default_options[:imaginary_option]
      expect(@child1.default_options[:imaginary_option].call).to eq(imaginary_option.call)
      expect(@child1.default_options[:imaginary_option]).not_to be_equal imaginary_option
    end

    it "inherits default_cookies from the parent class" do
      @parent.cookies 'type' => 'chocolate_chip'
      expect(@child1.default_cookies).to eq({"type" => "chocolate_chip"})
      @child1.cookies 'type' => 'snickerdoodle'
      expect(@child1.default_cookies).to eq({"type" => "snickerdoodle"})
      expect(@child2.default_cookies).to eq({"type" => "chocolate_chip"})
    end

    it "doesn't modify the parent's default cookies" do
      @parent.cookies 'type' => 'chocolate_chip'

      @child1.cookies 'type' => 'snickerdoodle'
      expect(@child1.default_cookies).to eq({"type" => "snickerdoodle"})

      expect(@parent.default_cookies).to eq({"type" => "chocolate_chip"})
    end
  end

  describe "grand parent with inherited callback" do
    before do
      @grand_parent = Class.new do
        def self.inherited(subclass)
          subclass.instance_variable_set(:@grand_parent, true)
        end
      end
      @parent = Class.new(@grand_parent) do
        include HTTParty
      end
    end
    it "continues running the #inherited on the parent" do
      child = Class.new(@parent)
      expect(child.instance_variable_get(:@grand_parent)).to be_truthy
    end
  end

  describe "parsing a response whose content type is capitalized" do
    it "parses the body like any other json response" do
      stub_request(:get, "http://example.com/")
        .to_return(body: '{"a":1}', headers: { "Content-Type" => "Application/JSON; charset=UTF-8" })

      expect(HTTParty.get("http://example.com/").parsed_response).to eq("a" => 1)
    end
  end

  describe "#get" do
    it "should be able to get html" do
      stub_http_response_with('example.html')
      expect(HTTParty.get('http://www.example.com').parsed_response).to eq(file_fixture('example.html'))
    end

    it "should be able to get chunked html" do
      chunks = %w(Chunk1 Chunk2 Chunk3 Chunk4)
      stub_chunked_http_response_with(chunks)

      expect(
        HTTParty.get('http://www.google.com') do |fragment|
          expect(chunks).to include(fragment)
        end.parsed_response
      ).to eq(chunks.join)
    end

    it "should return an empty body if stream_body option is turned on" do
      chunks = %w(Chunk1 Chunk2 Chunk3 Chunk4)
      options = {stream_body: true, format: 'html'}
      stub_chunked_http_response_with(chunks, options)

      expect(
        HTTParty.get('http://www.google.com', options) do |fragment|
          expect(chunks).to include(fragment)
          expect(fragment.code).to eql 200
          expect(fragment.http_response).to be
        end.parsed_response
      ).to eq(nil)
    end

    context 'when streaming body' do
      let(:chunk) { 'Content'.force_encoding('ascii-8bit') }
      let(:options) { { stream_body: true } }
      before do
        stub_chunked_http_response_with([chunk], options) do |response|
          allow(response).to receive(:[]).with('content-type').and_return('text/plain; charset = "utf-8"')
          allow(response).to receive(:[]).with('content-encoding').and_return(nil)
        end
      end

      specify do
        HTTParty.get('http://www.google.com', options) do |fragment|
          expect(fragment.encoding).to eq(Encoding.find("UTF-8"))
        end
      end
    end

    context 'when a UTF-16 body arrives in several fragments' do
      let(:body) { "﻿héllo".encode('UTF-16LE') }
      before do
        stub_chunked_http_response_with(body.b.scan(/.{1,4}/mn)) do |response|
          allow(response).to receive(:[]).with('content-type').and_return('text/plain; charset=utf-16')
          allow(response).to receive(:[]).with('content-encoding').and_return(nil)
        end
      end

      it "uses the byte order mark of the first fragment for all of them" do
        encodings = []
        response = HTTParty.get('http://www.google.com') { |fragment| encodings << fragment.encoding }

        expect(encodings).to eq([Encoding::UTF_16LE] * 3)
        expect(response.body).to eq(body)
      end
    end

    it "should be able parse response type json automatically" do
      stub_http_response_with('twitter.json')
      tweets = HTTParty.get('http://twitter.com/statuses/public_timeline.json')
      expect(tweets.size).to eq(20)
      expect(tweets.first['user']).to eq({
        "name"              => "Pyk",
        "url"               => nil,
        "id"                => "7694602",
        "description"       => nil,
        "protected"         => false,
        "screen_name"       => "Pyk",
        "followers_count"   => 1,
        "location"          => "Opera Plaza, California",
        "profile_image_url" => "http://static.twitter.com/images/default_profile_normal.png"
      })
    end

    it "should strip a utf-8 bom from json responses without a charset" do
      stub_request(:get, 'http://example.com/bom.json')
        .to_return(body: "\xEF\xBB\xBF{\"hi\":\"yo\"}".b, headers: { 'Content-Type' => 'application/json' })
      expect(HTTParty.get('http://example.com/bom.json').parsed_response).to eq({ "hi" => "yo" })
    end

    it "should not strip utf-8 bom bytes from binary responses" do
      body = "\xEF\xBB\xBF\x00\x01\x02\x03\x04".b
      stub_request(:get, 'http://example.com/file.bin')
        .to_return(body: body, headers: { 'Content-Type' => 'application/octet-stream' })
      expect(HTTParty.get('http://example.com/file.bin').parsed_response).to eq(body)
    end

    it "should not share the string between body and parsed_response for utf-8 text" do
      stub_request(:get, 'http://example.com/hello.txt')
        .to_return(body: "hello", headers: { 'Content-Type' => 'text/plain; charset=utf-8' })
      response = HTTParty.get('http://example.com/hello.txt')
      response.parsed_response << "!"
      expect(response.body).to eq("hello")
    end

    it "should be able parse response type xml automatically" do
      stub_http_response_with('twitter.xml')
      tweets = HTTParty.get('http://twitter.com/statuses/public_timeline.xml')
      expect(tweets['statuses'].size).to eq(20)
      expect(tweets['statuses'].first['user']).to eq({
        "name"              => "Magic 8 Bot",
        "url"               => nil,
        "id"                => "17656026",
        "description"       => "ask me a question",
        "protected"         => "false",
        "screen_name"       => "magic8bot",
        "followers_count"   => "90",
        "profile_image_url" => "http://s3.amazonaws.com/twitter_production/profile_images/65565851/8ball_large_normal.jpg",
        "location"          => nil
      })
    end

    it "should be able parse response type csv automatically" do
      stub_http_response_with('twitter.csv')
      profile = HTTParty.get('http://twitter.com/statuses/profile.csv')
      expect(profile.size).to eq(2)
      expect(profile[0]).to eq(%w(name url id description protected screen_name followers_count profile_image_url location))
      expect(profile[1]).to eq(["Magic 8 Bot", nil, "17656026", "ask me a question", "false", "magic8bot", "90", "http://s3.amazonaws.com/twitter_production/profile_images/65565851/8ball_large_normal.jpg", nil])
    end

    it "should not get undefined method add_node for nil class for the following xml" do
      stub_http_response_with('undefined_method_add_node_for_nil.xml')
      result = HTTParty.get('http://foobar.com')
      expect(result.parsed_response).to eq({"Entities" => {"href" => "https://s3-sandbox.parature.com/api/v1/5578/5633/Account", "results" => "0", "total" => "0", "page_size" => "25", "page" => "1"}})
    end

    it "should parse empty response fine" do
      stub_http_response_with('empty.xml')
      result = HTTParty.get('http://foobar.com')
      expect(result).to be_nil
    end

    it "should accept http URIs" do
      stub_http_response_with('example.html')
      expect do
        HTTParty.get('http://example.com')
      end.not_to raise_error
    end

    it "should accept https URIs" do
      stub_http_response_with('example.html')
      expect do
        HTTParty.get('https://example.com')
      end.not_to raise_error
    end

    it "should accept webcal URIs" do
      uri = 'http://google.com/'
      stub_request(:get, uri).to_return(body: 'stuff')
      uri = 'webcal://google.com/'
      expect do
        HTTParty.get(uri)
      end.not_to raise_error
    end

    it "should raise an InvalidURIError on URIs that can't be parsed at all" do
      expect do
        HTTParty.get("It's the one that says 'Bad URI'")
      end.to raise_error(URI::InvalidURIError)
    end
  end

  describe "module-level request methods" do
    [:post, :patch, :put, :delete, :move, :copy, :head, :options, :mkcol, :lock, :unlock].each do |verb|
      it "sends #{verb.to_s.upcase} with HTTParty.#{verb}" do
        stub_request(verb, "http://example.com/resource").to_return(headers: { "X-Verb" => verb.to_s })
        expect(HTTParty.public_send(verb, "http://example.com/resource").headers["x-verb"]).to eq(verb.to_s)
      end
    end

    it "passes options through" do
      stub_request(:post, "http://example.com/resource").with(body: "a=1", headers: { "X-Test" => "yes" })
      response = HTTParty.post("http://example.com/resource", body: "a=1", headers: { "X-Test" => "yes" })
      expect(response.code).to eq(200)
    end
  end

  describe "#build_request" do
    it "should build a request object" do
      stub_http_response_with('example.html')
      request = HTTParty.build_request(Net::HTTP::Get, "http://www.example.com")
      expect(request).to be_a(HTTParty::Request)
      expect(request.perform.parsed_response).to eq(file_fixture('example.html'))
    end
  end

  describe "with foul error handling" do
    let(:uri) { "http://api.foo.com/v1" }

    it "wraps common net/http errors when foul option is enabled" do
      stub_request(:get, uri).to_raise(Errno::ECONNREFUSED)

      expect do
        HTTParty.get(uri, foul: true)
      end.to raise_error(HTTParty::Foul) do |error|
        expect(error.cause).to be_a(Errno::ECONNREFUSED)
      end
    end

    it "works via inclusion of httparty when foul option is enabled" do
      error = Errno::ECONNREFUSED.new("connection refused")
      stub_request(:get, uri).to_raise(error)

      klass = Class.new do
        include HTTParty
        foul true
      end

      expect do
        klass.get(uri)
      end.to raise_error(HTTParty::Foul) do |error|
        expect(error.cause).to be_a(Errno::ECONNREFUSED)
      end
    end

    it "skips via inclusion of httparty when foul option is disabled" do
      error = Errno::ECONNREFUSED.new("connection refused")
      stub_request(:get, uri).to_raise(error)

      klass = Class.new do
        include HTTParty
        foul false
      end

      expect do
        klass.get(uri)
      end.to raise_error(Errno::ECONNREFUSED)
    end

    it "does not wrap errors when foul option is disabled" do
      stub_request(:get, uri).to_raise(Errno::ECONNREFUSED)

      expect do
        HTTParty.get(uri)
      end.to raise_error(Errno::ECONNREFUSED)
    end

    context "with different network errors" do
      network_errors = [
        EOFError.new("end of file reached"),
        Errno::ECONNABORTED.new("connection aborted"),
        Errno::ECONNRESET.new("connection reset"),
        Errno::EHOSTUNREACH.new("host unreachable"),
        Net::ReadTimeout.new("read timeout"),
        OpenSSL::SSL::SSLError.new("certificate verify failed"),
        SocketError.new("failed to lookup hostname")
      ]

      network_errors.each do |error|
        it "wraps #{error.class} via cause" do
          stub_request(:get, uri).to_raise(error)

          expect do
            HTTParty.get(uri, foul: true)
          end.to raise_error(HTTParty::Foul) do |foul|
            expect(foul.cause).to be_a(error.class)
            expect(foul.message).to include(error.message)
            expect(foul.message).to include(error.class.name)
          end
        end
      end
    end

    context "with non-network errors" do
      it "does not wrap standard errors" do
        stub_request(:get, uri).to_raise(StandardError.new("regular error"))

        expect do
          HTTParty.get(uri, foul: true)
        end.to raise_error(StandardError, "regular error")
      end

      it "does not wrap HTTParty::ResponseError" do
        stub_request(:get, uri).to_return(status: 404)

        expect do
          HTTParty.get(uri, foul: true)
        end.not_to raise_error
      end
    end

    context "error message and access" do
      let(:error) { Errno::ECONNREFUSED.new("connection refused") }

      before do
        stub_request(:get, uri).to_raise(error)
      end

      it "provides access to original error via cause" do
        begin
          HTTParty.get(uri, foul: true)
        rescue HTTParty::Foul => e
          expect(e.cause).to eq(error)
          expect(e.message).to include("ECONNREFUSED")
          expect(e.message).to include("connection refused")
        end
      end
    end
  end
end
