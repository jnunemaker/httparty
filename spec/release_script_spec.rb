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

      environment = { 'PATH' => ENV.fetch('PATH'), 'HOME' => directory, 'GIT_CONFIG_NOSYSTEM' => '1' }
      options = { chdir: directory, unsetenv_others: true }
      _, error, status = Open3.capture3(environment, 'git', 'init', '-q', **options)
      expect(status.success?).to be(true), error
      _, error, status = Open3.capture3(
        environment, 'git', 'symbolic-ref', 'HEAD', 'refs/heads/main-preview', **options
      )
      expect(status.success?).to be(true), error
      _, error, status = Open3.capture3(
        environment, 'git', '-c', 'user.name=Test', '-c', 'user.email=test@example.com',
        'commit', '-qm', 'Initial commit', '--allow-empty', **options
      )
      expect(status.success?).to be(true), error

      output, error, status = Open3.capture3(
        environment.merge('PATH' => [directory, environment.fetch('PATH')].join(File::PATH_SEPARATOR)),
        'sh', 'script/release', **options
      )

      expect(status.exitstatus).to eq(1)
      expect(output).to eq("Only release from the main branch.\n")
      expect(error).to be_empty
    end
  end
end
