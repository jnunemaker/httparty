# httparty

[![CI](https://github.com/jnunemaker/httparty/actions/workflows/ci.yml/badge.svg)](https://github.com/jnunemaker/httparty/actions/workflows/ci.yml)

Makes http fun again! Ain't no party like a httparty, because a httparty don't stop.

## Install

```
gem install httparty
```

## Requirements

- Ruby 2.7.0 or higher
- You like to party!

## Examples

```ruby
# Use the class methods to get down to business quickly
response = HTTParty.get('https://api.stackexchange.com/2.2/questions?site=stackoverflow')

puts response.body, response.code, response.message, response.headers.inspect

# Or wrap things up in your own class
class StackExchange
  include HTTParty
  base_uri 'api.stackexchange.com'

  def initialize(service, page)
    @options = { query: { site: service, page: page } }
  end

  def questions
    self.class.get("/2.2/questions", @options)
  end

  def users
    self.class.get("/2.2/users", @options)
  end
end

stack_exchange = StackExchange.new("stackoverflow", 1)
puts stack_exchange.questions
puts stack_exchange.users
```

See the [examples directory](http://github.com/jnunemaker/httparty/tree/main/examples) for even more goodies.

### Posting an indexed form array

HTTParty encodes a hash body as form data. For an endpoint that expects keys
such as `items[0][name]`, pass a `query_string_normalizer` for that request.
This example encodes only the `items` field and its scalar values.

```ruby
require 'httparty'
require 'uri'

encode_items = proc do |form|
  pairs = []
  form.fetch(:items).each_with_index do |item, index|
    item.each { |key, value| pairs << ["items[#{index}][#{key}]", value] }
  end
  URI.encode_www_form(pairs)
end

HTTParty.post(
  'https://example.com/orders',
  body: { items: [{ name: 'Tea & coffee' }, { name: 'Biscuits', quantity: 2 }] },
  query_string_normalizer: encode_items
)
```

To send JSON, serialize the body with `JSON.generate` and set the
`Content-Type` header to `application/json`. The `format` option controls
how HTTParty parses the response.

## Command Line Interface

httparty also includes the executable `httparty` which can be
used to query web services and examine the resulting output. By default
it will output the response as a pretty-printed Ruby object (useful for
grokking the structure of output). This can also be overridden to output
formatted XML or JSON. Execute `httparty --help` for all the
options. Below is an example of how easy it is.

```
httparty "https://api.stackexchange.com/2.2/questions?site=stackoverflow"
```

## Help and Docs

- [Docs](https://github.com/jnunemaker/httparty/tree/main/docs)
- https://github.com/jnunemaker/httparty/discussions
- https://www.rubydoc.info/github/jnunemaker/httparty

## Contributing

- Fork the project.
- Run `bundle`
- Run `bundle exec rake`
- Make your feature addition or bug fix.
- Add tests for it. This is important so I don't break it in a future version unintentionally.
- Run `bundle exec rake` (No, REALLY :))
- Commit your changes. Keep unrelated Rakefile and history changes out of the PR.
- Leave version bumps to the maintainers. See the [release instructions](AGENTS.md#releasing).
- Send me a pull request. Bonus points for topic branches.
