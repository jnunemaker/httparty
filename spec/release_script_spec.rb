require 'spec_helper'
require 'fileutils'
require 'open3'
require 'tmpdir'

RSpec.describe 'script/release' do
  it 'rejects a branch whose name starts with main before building the gem' do
    Dir.mktmpdir do |directory|
      script_dir = File.join(directory, 'script')
      FileUtils.mkdir_p(script_dir)
      FileUtils.cp(File.expand_path('../script/release', __dir__), script_dir)
      File.write(File.join(directory, 'gem'), "#!/bin/sh\necho 'unexpected gem build'\nexit 1\n")
      File.chmod(0o755, File.join(directory, 'gem'))

      _, error, status = Open3.capture3('git', 'init', '-q', '-b', 'main-preview', chdir: directory)
      expect(status.success?).to be(true), error
      _, error, status = Open3.capture3(
        'git', '-c', 'user.name=Test', '-c', 'user.email=test@example.com',
        '-c', 'commit.gpgsign=false', 'commit', '-qm', 'Initial commit', '--allow-empty', chdir: directory
      )
      expect(status.success?).to be(true), error

      output, error, status = Open3.capture3(
        { 'PATH' => [directory, ENV.fetch('PATH')].join(File::PATH_SEPARATOR) },
        'sh', 'script/release', chdir: directory
      )

      expect(status.exitstatus).to eq(1)
      expect(output).to eq("Only release from the main branch.\n")
      expect(error).to be_empty
    end
  end
end
