require 'spec_helper'
require 'fileutils'
require 'open3'
require 'tmpdir'

RSpec.describe 'script/release when pushing main fails' do
  it 'fails without creating a tag or reporting a successful push' do
    Dir.mktmpdir do |directory|
      script_dir = File.join(directory, 'script')
      FileUtils.mkdir_p(script_dir)
      FileUtils.cp(File.expand_path('../script/release', __dir__), script_dir)
      File.write(File.join(directory, 'gem'), "#!/bin/sh\ntouch httparty-99.0.0.gem\n")
      File.write(File.join(directory, 'git'), <<~SH)
        #!/bin/sh
        case "$*" in
          branch) echo '* main' ;;
          'symbolic-ref --quiet HEAD') echo refs/heads/main ;;
          'rev-parse --verify refs/heads/main') echo 0123456789012345678901234567890123456789 ;;
          'fetch -t origin'|'tag -l') ;;
          'tag v99.0.0'*) echo 'unexpected release tag' >&2 ;;
          'push origin 0123456789012345678901234567890123456789:refs/heads/main')
            echo 'main push rejected' >&2
            exit 1 ;;
          *) echo "unexpected git command: $*" >&2; exit 2 ;;
        esac
      SH
      File.chmod(0o755, *%w[gem git].map { |file| File.join(directory, file) })

      output, error, status = Open3.capture3(
        { 'PATH' => [directory, ENV.fetch('PATH')].join(File::PATH_SEPARATOR) },
        'sh', 'script/release', chdir: directory
      )

      expect(status.exitstatus).to eq(1)
      expect(output).to eq("Releasing v99.0.0\n")
      expect(error).to eq("main push rejected\n")
    end
  end
end
