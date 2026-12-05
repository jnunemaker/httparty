require 'spec_helper'
require 'stringio'
require 'tempfile'

RSpec.describe HTTParty::Request::Body do
  describe '#call' do
    let(:options) { {} }

    subject { described_class.new(params, **options).call }

    context 'when params is string' do
      let(:params) { 'name=Bob%20Jones' }

      it { is_expected.to eq params }
    end

    context 'when params is hash' do
      let(:params) { { people: ["Bob Jones", "Mike Smith"] } }
      let(:converted_params) { "people%5B%5D=Bob%20Jones&people%5B%5D=Mike%20Smith"}

      it { is_expected.to eq converted_params }

      context 'when params has file' do
        before do
          allow(HTTParty::Request::MultipartBoundary)
            .to receive(:generate).and_return("------------------------c772861a5109d5ef")
        end

        let(:file) { File.open('spec/fixtures/tiny.gif') }
        let(:params) do
          {
            user: {
              avatar: file,
              first_name: 'John',
              last_name: 'Doe',
              enabled: true
            }
          }
        end
        let(:expected_file_name) { 'tiny.gif' }
        let(:expected_file_contents) { "GIF89a\u0001\u0000\u0001\u0000\u0000\xFF\u0000,\u0000\u0000\u0000\u0000\u0001\u0000\u0001\u0000\u0000\u0002\u0000;" }
        let(:expected_content_type) { 'image/gif' }
        let(:multipart_params) do
          ("--------------------------c772861a5109d5ef\r\n" \
          "Content-Disposition: form-data; name=\"user[avatar]\"; filename=\"#{expected_file_name}\"\r\n" \
          "Content-Type: #{expected_content_type}\r\n" \
          "\r\n" \
          "#{expected_file_contents}\r\n" \
          "--------------------------c772861a5109d5ef\r\n" \
          "Content-Disposition: form-data; name=\"user[first_name]\"\r\n" \
          "\r\n" \
          "John\r\n" \
          "--------------------------c772861a5109d5ef\r\n" \
          "Content-Disposition: form-data; name=\"user[last_name]\"\r\n" \
          "\r\n" \
          "Doe\r\n" \
          "--------------------------c772861a5109d5ef\r\n" \
          "Content-Disposition: form-data; name=\"user[enabled]\"\r\n" \
          "\r\n" \
          "true\r\n" \
          "--------------------------c772861a5109d5ef--\r\n").b
        end

        it { is_expected.to eq multipart_params }

        it { expect { subject }.not_to change { file.pos } }

        context 'when passing multipart as an option' do
          let(:options) { { force_multipart: true } }
          let(:params) do
            {
              user: {
                first_name: 'John',
                last_name: 'Doe',
                enabled: true
              }
            }
          end
          let(:multipart_params) do
            ("--------------------------c772861a5109d5ef\r\n" \
            "Content-Disposition: form-data; name=\"user[first_name]\"\r\n" \
            "\r\n" \
            "John\r\n" \
            "--------------------------c772861a5109d5ef\r\n" \
            "Content-Disposition: form-data; name=\"user[last_name]\"\r\n" \
            "\r\n" \
            "Doe\r\n" \
            "--------------------------c772861a5109d5ef\r\n" \
            "Content-Disposition: form-data; name=\"user[enabled]\"\r\n" \
            "\r\n" \
            "true\r\n" \
            "--------------------------c772861a5109d5ef--\r\n").b
          end

          it { is_expected.to eq multipart_params }

        end

        context 'file object responds to original_filename' do
          let(:some_temp_file) { Tempfile.new(['some_temp_file','.gif']) }
          let(:expected_file_name) { "some_temp_file.gif" }
          let(:expected_file_contents) { "Hello" }
          let(:file) { double(:mocked_action_dispatch, path: some_temp_file.path, original_filename: 'some_temp_file.gif', read: expected_file_contents) }

          before { some_temp_file.write('Hello') }

          it { is_expected.to eq multipart_params }
        end

        context 'when file name contains [ " \r \n ]' do
          let(:options) { { force_multipart: true } }
          let(:some_temp_file) { Tempfile.new(['basefile', '.txt']) }
          let(:file_content) { 'test' }
          let(:raw_filename) { "dummy=tampering.sh\"; \r\ndummy=a.txt" }
          let(:expected_file_name) { 'dummy=tampering.sh%22; %0D%0Adummy=a.txt' }
          let(:file) { double(:mocked_action_dispatch, path: some_temp_file.path, original_filename: raw_filename, read: file_content) }
          let(:params) do
            {
              user: {
                attachment_file: file,
                enabled: true
              }
            }
          end
          let(:multipart_params) do
            ("--------------------------c772861a5109d5ef\r\n" \
            "Content-Disposition: form-data; name=\"user[attachment_file]\"; filename=\"#{expected_file_name}\"\r\n" \
            "Content-Type: text/plain\r\n" \
            "\r\n" \
            "test\r\n" \
            "--------------------------c772861a5109d5ef\r\n" \
            "Content-Disposition: form-data; name=\"user[enabled]\"\r\n" \
            "\r\n" \
            "true\r\n" \
            "--------------------------c772861a5109d5ef--\r\n").b
          end

          it { is_expected.to eq multipart_params }

        end

        context 'when file is binary data and params contain non-ascii characters' do
          let(:file) { File.open('spec/fixtures/tiny.gif', 'rb') }
          let(:params) do
            {
              user: "Jöhn Döé",
              enabled: true,
              avatar: file,
            }
          end

          it 'does not raise encoding errors' do
            expect { subject }.not_to raise_error
          end

          it 'produces valid binary multipart body' do
            result = subject
            expect(result.encoding).to eq(Encoding::BINARY)
            expect(result).to include("Jöhn Döé".b)
          end

          it 'concatenates binary file data with UTF-8 text without corruption' do
            result = subject
            # Should contain both the UTF-8 user field and binary GIF data
            expect(result).to include('Content-Disposition: form-data; name="user"'.b)
            expect(result).to include("Jöhn Döé".b)
            expect(result).to include('Content-Disposition: form-data; name="avatar"'.b)
            expect(result).to include("GIF89a".b) # GIF file header
          end
        end
      end
    end
  end

  describe 'a multipart body with an array of hashes' do
    it 'sends every field of every hash' do
      body = described_class.new({ user: { pets: [{ name: 'a', age: 1 }, { name: 'b', age: 2 }] } }, force_multipart: true).call
      parts = body.scan(/name="([^"]+)"\r\n\r\n([^\r]*)\r\n/)
      expect(parts).to eq([
        ['user[pets][][name]', 'a'], ['user[pets][][age]', '1'],
        ['user[pets][][name]', 'b'], ['user[pets][][age]', '2']
      ])
    end

    it 'sends a file that is not the first field of its hash, buffered and streamed' do
      file = File.open('spec/fixtures/tiny.gif')
      body = described_class.new({ user: { files: [{ note: 'n', file: file }] } }, force_multipart: true)

      expect(body.call.scan(/form-data; name="([^"]+)"/).flatten).to eq(['user[files][][note]', 'user[files][][file]'])
      expect(body.prepared_parts.map { |key, _value, is_file| [key, is_file] }).to eq([
        ['user[files][][note]', false], ['user[files][][file]', true]
      ])
    end

    it 'adds no part for an empty hash in the array' do
      body = described_class.new({ user: { items: [{}], name: 'n' } }, force_multipart: true).call
      expect(body.scan(/form-data; name="([^"]*)"/).flatten).to eq(['user[name]'])
    end
  end

  describe 'a multipart field name containing [ " \r \n ]' do
    let(:name) { "note\"; filename=\"x.sh\"\r\nContent-Type: text/html\r\n\r\nhi" }
    let(:escaped) { 'note%22; filename=%22x.sh%22%0D%0AContent-Type: text/html%0D%0A%0D%0Ahi' }

    def dispositions(body)
      body.scan(/^Content-Disposition: .*$/).map(&:chomp)
    end

    it 'is escaped in the buffered body, on its own and inside a nested key' do
      body = described_class.new({ name => 'v', user: { name => 'v' } }, force_multipart: true).call
      expect(dispositions(body)).to eq([
        %(Content-Disposition: form-data; name="#{escaped}"),
        %(Content-Disposition: form-data; name="user[#{escaped}]")
      ])
    end

    it 'is escaped in the streamed body, for the file and the other fields' do
      file = File.open('spec/fixtures/tiny.gif', 'rb')
      body = described_class.new({ name => 'v', "#{name}2" => file })
      expect(body).to be_streaming
      streamed = body.to_stream.read

      expect(dispositions(streamed)).to eq([
        %(Content-Disposition: form-data; name="#{escaped}"),
        %(Content-Disposition: form-data; name="#{escaped}2"; filename="tiny.gif")
      ])
      expect(streamed.bytesize).to eq(body.to_stream.size)
    ensure
      file&.close
    end

    it 'leaves other names alone, even ones that are not valid in their encoding' do
      file = File.open('spec/fixtures/tiny.gif', 'rb')
      params = { :note => 'v', "caf\u00e9" => 'v', "a\xFFb" => 'v', 'f' => file }
      body = described_class.new(params)
      streamed = body.to_stream.read
      buffered = body.call

      expect(buffered.scan(/form-data; name="([^"]*)"/n).flatten).to eq(['note', "caf\u00e9".b, "a\xFFb".b, 'f'])
      expect(streamed.sub(/filename="tiny.gif".*/m, '')).to eq(buffered.sub(/filename="tiny.gif".*/m, ''))
    ensure
      file&.close
    end
  end

  describe "a file part's own content_type" do
    let(:upload_class) do
      Struct.new(:content_type) do
        def path; 'a.txt'; end
        def original_filename; 'a.txt'; end
        def read(*); 'data'; end
        def rewind; end
        def size; 4; end
      end
    end

    it 'is sent as the part Content-Type' do
      body = described_class.new({ file: upload_class.new('text/csv') }, force_multipart: true).call
      expect(body).to include("filename=\"a.txt\"\r\nContent-Type: text/csv\r\n\r\ndata")
    end

    it 'raises when it would add header lines to the part, buffered and streamed' do
      upload = upload_class.new("text/plain\r\nContent-Disposition: form-data; name=\"admin\"")
      body = described_class.new({ file: upload })

      expect { body.call }.to raise_error(ArgumentError, /cannot include CR\/LF/)
      expect { body.to_stream.size }.to raise_error(ArgumentError, /cannot include CR\/LF/)
    end
  end

  describe "a file part's content" do
    let(:upload_class) do
      Class.new(StringIO) do
        def path; 'a.txt'; end
        def read(*); super&.force_encoding(Encoding::UTF_8)&.freeze; end
      end
    end

    it 'is sent when read returns frozen strings, buffered and streamed' do
      body = described_class.new({ file: upload_class.new('Jöhn') })
      expect(body.call).to include("Content-Type: text/plain\r\n\r\nJöhn\r\n".b)
      expect(body.to_stream.read).to include("Content-Type: text/plain\r\n\r\nJöhn\r\n".b)
    end

    it 'leaves the string returned by read unchanged' do
      content = 'Jöhn'.dup
      file = double(:mocked_action_dispatch, path: 'a.txt', read: content)
      described_class.new({ file: file }).call
      expect(content.encoding).to eq(Encoding::UTF_8)
    end
  end

  describe '#multipart?' do
    let(:force_multipart) { false }
    let(:file) { File.open('spec/fixtures/tiny.gif') }

    subject { described_class.new(params, force_multipart: force_multipart).multipart? }

    context 'when params does not respond to to_hash' do
      let(:params) { 'name=Bob%20Jones' }

      it { is_expected.to be false }
    end

    context 'when params responds to to_hash' do
      class HashLike
        def initialize(hash)
          @hash = hash
        end

        def to_hash
          @hash
        end
      end

      class ArrayLike
        def initialize(ary)
          @ary = ary
        end

        def to_ary
          @ary
        end
      end

      context 'when force_multipart is true' do
        let(:params) { { name: 'Bob Jones' } }
        let(:force_multipart) { true }

        it { is_expected.to be true }
      end

      context 'when it does not contain a file' do
        let(:hash_like_param) { HashLike.new(first: 'Bob', last: ArrayLike.new(['Jones'])) }
        let(:params) { { name: ArrayLike.new([hash_like_param]) } }

        it { is_expected.to eq false }
      end

      context 'when it contains file' do
        let(:hash_like_param) { HashLike.new(first: 'Bob', last: 'Jones', file: ArrayLike.new([file])) }
        let(:params) { { name: ArrayLike.new([hash_like_param]) } }

        it { is_expected.to be true }
      end
    end
  end

  describe '#streaming?' do
    let(:file) { File.open('spec/fixtures/tiny.gif') }

    after { file.close }

    context 'when params contains a file' do
      let(:params) { { avatar: file } }
      subject { described_class.new(params) }

      it { expect(subject.streaming?).to be true }
    end

    context 'when force_multipart but no file' do
      let(:params) { { name: 'John' } }
      subject { described_class.new(params, force_multipart: true) }

      it { expect(subject.streaming?).to be false }
    end

    context 'when params is a string' do
      let(:params) { 'name=John' }
      subject { described_class.new(params) }

      it { expect(subject.streaming?).to be false }
    end
  end

  describe '#to_stream' do
    let(:file) { File.open('spec/fixtures/tiny.gif', 'rb') }

    after { file.close }

    context 'when streaming is possible' do
      let(:params) { { avatar: file } }
      subject { described_class.new(params) }

      it 'returns a StreamingMultipartBody' do
        expect(subject.to_stream).to be_a(HTTParty::Request::StreamingMultipartBody)
      end

      it 'produces equivalent content to call' do
        allow(HTTParty::Request::MultipartBoundary).to receive(:generate).and_return('test-boundary')

        stream = subject.to_stream
        file.rewind
        streamed_content = stream.read

        file.rewind
        body = described_class.new(params)
        allow(HTTParty::Request::MultipartBoundary).to receive(:generate).and_return('test-boundary')
        regular_content = body.call

        expect(streamed_content).to eq(regular_content)
      end
    end

    context 'when streaming is not possible' do
      let(:params) { { name: 'John' } }
      subject { described_class.new(params, force_multipart: true) }

      it 'returns nil' do
        expect(subject.to_stream).to be_nil
      end
    end
  end
end
