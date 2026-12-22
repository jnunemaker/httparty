# httparty

Makes http fun again!

## Table of contents
- [Parsing JSON](#parsing-json)
- [Parsing XML](#parsing-xml)
- [File Uploads (Multipart)](#file-uploads-multipart)
- [Working with SSL](#working-with-ssl)
- [Timeouts and Retries](#timeouts-and-retries)
- [Proxies](#proxies)
- [Logging](#logging)

## Parsing JSON
If the response Content Type is `application/json`, HTTParty will parse the response and return Ruby objects such as a hash or array. The default behavior for parsing JSON will return keys as strings. This can be suppressed with the `format` option. To get hash keys as symbols:

```ruby
response = HTTParty.get('http://example.com', format: :plain)
JSON.parse response, symbolize_names: true
```

## Posting JSON
When using Content Type `application/json` with `POST`, `PUT` or `PATCH` requests, the body should be a string of valid JSON:

```ruby
# With written JSON
HTTParty.post('http://example.com', body: "{\"foo\":\"bar\"}", headers: { 'Content-Type' => 'application/json' })

# Using JSON.generate
HTTParty.post('http://example.com', body: JSON.generate({ foo: 'bar' }), headers: { 'Content-Type' => 'application/json' })

# Using object.to_json
HTTParty.post('http://example.com', body: { foo: 'bar' }.to_json, headers: { 'Content-Type' => 'application/json' })
```

## Parsing XML
If the response Content Type is `text/xml` or `application/xml`, HTTParty parses it into a hash with [multi_xml](https://github.com/sferik/multi_xml). multi_xml needs an XML library in your bundle: ox, nokogiri, libxml-ruby, oga or rexml. Ruby 2.7 always has rexml, but from Ruby 3.0 Bundler loads it only when it's in your bundle (listed in your Gemfile or needed by another gem). If your bundle has none of them, add one:

```ruby
# Gemfile
gem 'rexml' # or 'nokogiri' or 'ox'
```

Without one, the request still succeeds, but reading the parsed response raises an error (`MultiXml::NoParserError` in multi_xml 0.6 and later). To get the XML as a string instead, use the `format` option:

```ruby
response = HTTParty.get('http://example.com/user.xml')
response['user']['name'] # => "Jane"

response = HTTParty.get('http://example.com/user.xml', format: :plain)
response.parsed_response # => "<user><name>Jane</name></user>"
```

## File Uploads (Multipart)

When you include a `File` object in the body, HTTParty automatically uses `multipart/form-data` encoding:

```ruby
HTTParty.post('http://example.com/upload',
  body: {
    name: 'Foo Bar',
    avatar: File.open('/path/to/avatar.jpg')
  }
)
```

### Streaming Uploads for Large Files

For large file uploads, you can enable streaming mode to reduce memory usage. Instead of loading the entire file into memory, HTTParty will stream the file in chunks:

```ruby
HTTParty.post('http://example.com/upload',
  body: {
    name: 'Foo Bar',
    avatar: File.open('/path/to/large_file.zip')
  },
  stream_body: true
)
```

**Note:** Some servers may not handle streaming uploads correctly. If you encounter issues (e.g., 400 errors), try without the `stream_body` option.

## Working with SSL

You can use this guide to work with SSL certificates.

#### Using `pem` option

```ruby
# Use this example if you are using a pem file
# - cert.pem must contain the content of a PEM file having the private key appended (separated from the cert by a newline \n)
# - Use an empty string for the password if the cert is not password protected

class Client
  include HTTParty

  base_uri "https://example.com"
  pem File.read("#{File.expand_path('.')}/path/to/certs/cert.pem"), "123456"
end
```

#### Using `pkcs12` option

```ruby
# Use this example if you are using a pkcs12 file

class Client
  include HTTParty

  base_uri "https://example.com"
  pkcs12 File.read("#{File.expand_path('.')}/path/to/certs/cert.p12"), "123456"

  # Also send the p12 file's intermediate CA certificates, for servers that
  # require the full chain (pkcs12 only, Ruby 3.0+)
  extra_chain_cert
end
```

#### Using `ssl_ca_file` option

```ruby
# Use this example to verify the server against the CA certificates in a PEM file

class Client
  include HTTParty

  base_uri "https://example.com"
  ssl_ca_file "#{File.expand_path('.')}/path/to/certs/cert.pem"
end
```

#### Using `verify_callback` option

```ruby
# Use this example to log which certificate in the server's chain failed
# verification. The callback's return value is the verification result, so
# return preverify_ok to keep OpenSSL's decision.

class Client
  include HTTParty

  base_uri "https://example.com"
  verify_callback ->(preverify_ok, store_context) {
    unless preverify_ok
      cert = store_context.current_cert
      warn "SSL verification failed: #{cert.subject} (issuer #{cert.issuer}): #{store_context.error_string}"
    end
    preverify_ok
  }
end
```

#### Using `ssl_ca_path` option

```ruby
# Use this example to verify the server against a directory of CA certificates

class Client
  include HTTParty

  base_uri "https://example.com"
  ssl_ca_path '/path/to/certs'
end
```

You can also include all of these options with the call:

```ruby
class Client
  include HTTParty

  base_uri "https://example.com"

  def self.fetch
    get("/resources", pem: File.read("#{File.expand_path('.')}/path/to/certs/cert.pem"), pem_password: "123456")
  end
end
```

### Avoid SSL verification

In some cases you may want to skip SSL verification, because the entity that issued the certificate is not a valid one, but you still want to work with it. You can achieve this through:

```ruby
# Skips SSL certificate verification

class Client
  include HTTParty

  base_uri "https://example.com"
  pem File.read("#{File.expand_path('.')}/path/to/certs/cert.pem"), "123456"

  def self.fetch
    get("/resources", verify: false)
    # You can also use something like:
    # get("/resources", verify_peer: false)
  end
end
```

### HTTP Compression

The `Accept-Encoding` request header and `Content-Encoding` response header
are used to control compression (gzip, etc.) over the wire. Refer to
[RFC-2616](https://www.w3.org/Protocols/rfc2616/rfc2616-sec14.html) for details.
(For clarity: these headers are **not** used for character encoding i.e. `utf-8`
which is specified in the `Accept` and `Content-Type` headers.)

Unless you have specific requirements otherwise, we recommend to **not** set
the `Accept-Encoding` header on HTTParty requests. In this case, `Net::HTTP`
will set a sensible default compression scheme and automatically decompress the response.

If you explicitly set `Accept-Encoding`, there be dragons:

* If the HTTP response `Content-Encoding` received on the wire is `gzip` or `deflate`,
  `Net::HTTP` will automatically decompress it, and will omit `Content-Encoding`
  from your `HTTParty::Response` headers.

* For the following encodings, HTTParty will automatically decompress them if you include
  the required gem into your project. Similar to above, if decompression succeeds,
  `Content-Encoding` will be omitted from your `HTTParty::Response` headers.
  **Warning:** Support for these encodings is experimental and not fully battle-tested.

  | Content-Encoding | Required Gem |
  | --- | --- |
  | `br` (Brotli)      | [brotli](https://rubygems.org/gems/brotli) |
  | `compress` (LZW)   | [ruby-lzws](https://rubygems.org/gems/ruby-lzws) |
  | `zstd` (Zstandard) | [zstd-ruby](https://rubygems.org/gems/zstd-ruby) |

* For other encodings, `HTTParty::Response#body` will return the raw uncompressed byte string,
  and you'll need to inspect the `Content-Encoding` response header and decompress it yourself.
  In this case, `HTTParty::Response#parsed_response` will be `nil`.

* Lastly, you may use the `skip_decompression` option to disable all automatic decompression
  and always get `HTTParty::Response#body` in its raw form along with the `Content-Encoding` header.

```ruby
# Accept-Encoding=gzip,deflate can be safely assumed to be auto-decompressed

res = HTTParty.get('https://example.com/test.json', headers: { 'Accept-Encoding' => 'gzip,deflate,identity' })
JSON.parse(res.body) # safe


# Accept-Encoding=br,compress requires third-party gems

require 'brotli'
require 'lzws'
require 'zstd-ruby'
res = HTTParty.get('https://example.com/test.json', headers: { 'Accept-Encoding' => 'br,compress,zstd' })
JSON.parse(res.body)


# Accept-Encoding=* may return unhandled Content-Encoding

res = HTTParty.get('https://example.com/test.json', headers: { 'Accept-Encoding' => '*' })
encoding = res.headers['Content-Encoding']
if encoding
JSON.parse(your_decompression_handling(res.body, encoding))
else
# Content-Encoding not present implies decompressed
JSON.parse(res.body)
end


# Gimme the raw data!

res = HTTParty.get('https://example.com/test.json', skip_decompression: true)
encoding = res.headers['Content-Encoding']
JSON.parse(your_decompression_handling(res.body, encoding))
```

## Timeouts and Retries

HTTParty doesn't set timeouts of its own, so a request uses Net::HTTP's defaults: 60 seconds each to open the connection, read and write. Set shorter ones for anything a person is waiting on:

```ruby
# One request
HTTParty.get('https://example.com', timeout: 5) # open, read and write
HTTParty.get('https://example.com', open_timeout: 2, read_timeout: 10)

# Every request a class makes
class Client
  include HTTParty
  base_uri 'https://example.com'
  open_timeout 2
  read_timeout 10
end
```

`open_timeout`, `read_timeout` and `write_timeout` take precedence over `timeout`. `continue_timeout` is separate: for a request with an `Expect: 100-continue` header, it's how long to wait for the server's `100 Continue` before sending the body anyway, and `timeout` doesn't set it. Timeouts must be an Integer or a Float, and `max_retries` an Integer. The timeout class methods raise `ArgumentError` for anything else, but a request option of another type is silently ignored, so convert values read from `ENV` first (`Integer(ENV['API_TIMEOUT'])`).

A timeout raises `Net::OpenTimeout`, `Net::ReadTimeout` or `Net::WriteTimeout` (all `Timeout::Error`s), or `HTTParty::NetworkError` when `foul` is on.

Net::HTTP retries a request once, right away, if it times out or the connection fails after it opens, but only for idempotent methods (GET, HEAD, PUT, DELETE, OPTIONS and TRACE). A connection that fails to open isn't retried. So a GET with `read_timeout: 5` can take about 10 seconds before it raises. Use `max_retries` to change the number of retries:

```ruby
HTTParty.get('https://example.com', read_timeout: 5, max_retries: 0)

class Client
  include HTTParty
  default_options[:max_retries] = 0
end
```

## Proxies

Send requests through an HTTP proxy with the `http_proxy` class method or the `http_proxy*` request options. The user and password are optional. Each request option overrides only its own class setting, so a request that switches proxies should pass all four, using `nil` for no user and password.

```ruby
# One request
HTTParty.get('https://example.com',
  http_proxyaddr: 'proxy.example.com',
  http_proxyport: 8080,
  http_proxyuser: 'user',
  http_proxypass: 'pass')

# Every request a class makes
class Client
  include HTTParty
  base_uri 'https://example.com'
  http_proxy 'proxy.example.com', 8080, 'user', 'pass'
end
```

With neither set, Net::HTTP uses the proxy in the `http_proxy` environment variable (or `HTTP_PROXY`), such as `http://proxy.example.com:8080`, for `https` URLs too; it doesn't read `https_proxy`. A user and password in that URL are sent to the proxy (net-http before 0.3 sends them only on Linux, macOS and FreeBSD). Requests go direct to hosts listed in `no_proxy` (comma-separated; `example.com` also covers `api.example.com`) and to hosts that resolve to `127.x.x.x` or `::1`, such as `localhost`. `no_proxy` doesn't apply to a proxy set with `http_proxy` or `http_proxyaddr`.

To ignore the environment's proxy, pass `nil` as the proxy address:

```ruby
# One request
HTTParty.get('https://example.com', http_proxyaddr: nil)

# Every request a class makes
class Client
  include HTTParty
  http_proxy nil
end
```

## Logging

Pass a Ruby `Logger` to log each response. HTTParty logs at the `info` level in the `:apache` format unless you choose another level or format:

```ruby
require 'logger'

# One request
HTTParty.get('https://example.com/users', logger: Logger.new($stdout))
HTTParty.get('https://example.com/users', logger: Logger.new($stdout), log_level: :debug, log_format: :curl)

# Every request a class makes
class Client
  include HTTParty
  base_uri 'https://example.com'
  logger ::Logger.new($stdout), :debug, :curl
end
```

Inside a class that includes HTTParty, `Logger` means `HTTParty::Logger`, so write `::Logger` there.

- `:apache` writes one line per response with the status, the method, the URL or path you requested, and the `Content-Length`: `[HTTParty] [2026-12-21 23:51:21 -0500] 200 "GET /users" 23`
- `:logstash` writes the same fields as one JSON object per response. Ruby's `Logger` adds its own prefix to each line, so for bare JSON entries set `logger.formatter = ->(_, _, _, message) { "#{message}\n" }`.
- `:curl` writes the request (method, URL, the headers and query you passed, and the body) and the response (status, headers and body), in the style of `curl -v`.

Each redirect HTTParty follows gets its own entry, before the final response's. An unknown format name falls back to `:apache`.

To add your own format, register a class whose `initialize` takes the logger and level and whose `format` takes the request and response:

```ruby
class StatusFormatter
  def initialize(logger, level)
    @logger = logger
    @level = level
  end

  def format(request, response)
    @logger.public_send(@level, "#{response.code} #{request.path}")
  end
end

HTTParty::Logger.add_formatter(:status, StatusFormatter)
HTTParty.get('https://example.com/users', logger: Logger.new($stdout), log_format: :status)
```

`add_formatter` raises `HTTParty::Error` if the name is taken. `:status` and `'status'` are the same name.

To see the raw traffic, use `debug_output`. It passes the stream to Net::HTTP's `set_debug_output`, which writes each request and response as sent and received, headers and bodies included:

```ruby
# One request
HTTParty.get('https://example.com/users', debug_output: $stderr)

# Every request a class makes
class Client
  include HTTParty
  base_uri 'https://example.com'
  debug_output $stderr
end
```

The built-in formats write the request URL, so keep secrets out of URLs. The `:curl` format also writes the headers you pass, such as `Authorization` and cookies, and `debug_output` also writes the `basic_auth` credentials, so don't point either at shared logs in production.
