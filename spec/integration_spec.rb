# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

# Runs bin/mina against a temporary directory, with a stub in place of ssh,
# so the generated bash is executed rather than only compared as text.
RSpec.describe 'generated scripts' do
  let(:server) { Dir.mktmpdir }
  let(:current) { "#{server}/current" }
  let(:lock) { "#{server}/deploy.lock" }

  before do
    FileUtils.mkdir_p(["#{server}/releases", "#{server}/config"])
    File.write("#{server}/config/deploy.rb", <<~RUBY)
      require 'mina/deploy'
      set :domain, 'stubbed'
      set :deploy_to, '#{server}'

      task(:deploy) { deploy { command 'touch app' } }
      task(:broken_build) { deploy { command 'false' } }
      task(:broken_launch) { deploy { on(:launch) { command 'false' } } }
    RUBY
  end

  after { FileUtils.remove_entry(server) }

  def mina(task, env = {})
    env = { 'PATH' => "#{Mina.root_path('spec/support/bin')}:#{ENV.fetch('PATH')}", 'NO_COLOR' => '1' }.merge(env)
    command = [RbConfig.ruby, "-I#{Mina.root_path('lib')}", "-I#{Mina.root_path('tasks')}", Mina.root_path('bin/mina'), task]
    output, status = Open3.capture2e(env, *command, chdir: server)
    [status.success?, output]
  end

  def releases
    Dir.children("#{server}/releases").sort
  end

  describe 'deploy' do
    it 'creates a release, links it and unlocks' do
      expect(mina('deploy')).to match([true, /Deployed version 1/])
      expect(File.readlink(current)).to eq("#{server}/releases/1")
      expect(File).not_to exist(lock)
    end

    it 'lets only one of two simultaneous deploys through' do
      results = Array.new(2) { Thread.new { mina('deploy', 'SLOW_LS' => '1') } }.map(&:value)

      expect(results).to contain_exactly([true, /Deployed version 1/], [false, /another deployment is ongoing/])
      expect(Dir.children("#{server}/releases/1")).to eq(['app'])
      expect(File).not_to exist(lock)
    end

    it 'leaves the lock of another deploy in place' do
      FileUtils.touch(lock)

      expect(mina('deploy')).to match([false, /another deployment is ongoing/])
      expect(File).to exist(lock)
      expect(releases).to be_empty
    end

    it 'says so when the lock file cannot be created' do
      expect(mina('deploy', 'lock_file' => 'missing/deploy.lock')).to match([false, /could not create the lock file/])
      expect(releases).to be_empty
    end

    it 'removes the current symlink when the first deploy fails to launch' do
      expect(mina('broken_launch')).to match([false, /Deploy failed/])
      expect(File).not_to be_symlink(current)
      expect([releases, File.exist?(lock)]).to eq([[], false])
    end

    ['broken_build', 'broken_launch'].each do |task|
      it "goes back to the previous release after #{task}" do
        mina('deploy')

        expect(mina(task)).to match([false, /Deploy failed/])
        expect(File.realpath(current)).to eq(File.realpath("#{server}/releases/1"))
        expect([releases, File.exist?(lock)]).to eq([['1'], false])
      end
    end
  end

  describe 'setup' do
    before do
      File.write("#{server}/config/deploy.rb", <<~RUBY, mode: 'a')
        set :repository, '/local/app.git'
        set :shared_dirs, ['log']
        set :shared_files, ['config/database.yml']
        task(:setup) { command 'echo custom step' }
      RUBY
    end

    it 'creates the folders and can be run again' do
      2.times { expect(mina('setup')).to match([true, /custom step/]) }

      expect(Dir.glob('{releases,shared/**/*}', base: server)).to contain_exactly('releases', 'shared/config', 'shared/log')
    end

    ['shared', 'shared/log'].each do |path|
      it "stops with an error when #{path} cannot be created" do
        FileUtils.mkdir_p(File.dirname("#{server}/#{path}"))
        FileUtils.touch("#{server}/#{path}")

        success, output = mina('setup')
        expect(success).to be(false)
        expect(output).not_to include('custom step')
      end
    end
  end

  describe 'deploy:cleanup' do
    before do
      File.write("#{server}/config/deploy.rb", <<~RUBY, mode: 'a')
        task(:tidy_deploy) { deploy { invoke :'deploy:cleanup' } }
        task(:broken_tidy_deploy) do
          deploy do
            invoke :'deploy:cleanup'
            on(:launch) { command 'false' }
          end
        end
      RUBY
    end

    [['1', ['4']], ['2', ['3', '4']], ['5', ['1', '2', '3', '4']]].each do |keep, remaining|
      it "keeps #{remaining.size} of 4 releases when keep_releases is #{keep}" do
        4.times { mina('tidy_deploy', 'keep_releases' => keep) }

        expect(releases).to eq(remaining)
        expect(File.readlink(current)).to eq("#{server}/releases/4")
      end
    end

    it 'keeps the live release when the deploy fails' do
      mina('deploy')

      expect(mina('broken_tidy_deploy', 'keep_releases' => '1')).to match([false, /Deploy failed/])
      expect(releases).to eq(['1'])
      expect(File.realpath(current)).to eq(File.realpath("#{server}/releases/1"))
    end

    it 'does not undo the deploy when cleaning up fails' do
      expect(mina('tidy_deploy', 'keep_releases' => '1/0')).to match([true, /Could not clean up.*Deployed version 1/m])
      expect(releases).to eq(['1'])
      expect(File).not_to exist(lock)
    end

    it 'keeps the same number of releases when run on its own' do
      3.times { mina('deploy') }
      mina('deploy:cleanup', 'keep_releases' => '2')

      expect(releases).to eq(['2', '3'])
    end
  end

  describe 'tasks that only work inside a deploy block' do
    ['db_migrate', 'assets_precompile'].each do |task|
      it "stops rails:#{task} from running after the deploy block" do
        File.write("#{server}/config/deploy.rb", <<~RUBY, mode: 'a')
          require 'mina/rails'
          task(:misplaced) do
            deploy { command 'touch app' }
            invoke :'rails:#{task}'
          end
        RUBY

        expect(mina('misplaced')).to match([false, /Deployed version 1.*Can't be run outside deploy do block/m])
      end
    end
  end

  describe 'mina/git without mina/deploy' do
    before do
      File.write("#{server}/config/deploy.rb", <<~RUBY)
        require 'mina/git'
        set :domain, 'stubbed'
        set :deploy_to, '#{server}'
      RUBY
    end

    it 'prints the deployed revision' do
      FileUtils.mkdir_p(current)
      File.write("#{current}/.mina_git_revision", 'abc123')

      expect(mina('git:revision')).to match([true, /abc123/])
    end
  end

  describe 'rails:assets_precompile' do
    let(:app) { "#{server}/app_source" }

    before do
      write('app/assets/logo.svg', 'logo')
      write('vendor/assets/vendor.css', 'css')
      File.write("#{server}/config/deploy.rb", <<~RUBY, mode: 'a')
        require 'mina/rails'
        set :rake, 'echo running'

        task(:deploy_rails) do
          deploy do
            command 'cp -R #{app}/. .'
            invoke :'rails:assets_precompile'
          end
        end
      RUBY
    end

    def write(path, content)
      FileUtils.mkdir_p(File.dirname("#{app}/#{path}"))
      File.write("#{app}/#{path}", content)
    end

    it 'precompiles on the first deploy and skips when nothing has changed' do
      expect(mina('deploy_rails')).to match([true, /running assets:precompile/])
      expect(mina('deploy_rails')).to match([true, /Skipping asset precompilation/])
    end

    ['app/assets/app.css', 'app/javascript/application.js', 'yarn.lock'].each do |path|
      it "precompiles when #{path} changes" do
        write(path, 'old')
        mina('deploy_rails')
        expect(mina('deploy_rails')).to match([true, /Skipping asset precompilation/])

        write(path, 'new')
        expect(mina('deploy_rails')).to match([true, /running assets:precompile/])
      end
    end

    it 'precompiles when the first JavaScript file is added' do
      mina('deploy_rails')
      write('app/javascript/application.js', 'new')

      expect(mina('deploy_rails')).to match([true, /running assets:precompile/])
    end
  end

  describe 'rollback' do
    it 'goes back to the previous release' do
      2.times { mina('deploy') }

      expect(mina('rollback').first).to be(true)
      expect(File.readlink(current)).to eq("#{server}/releases/1")
      expect(releases).to eq(['1'])
    end

    it 'refuses to delete the only release' do
      mina('deploy')

      expect(mina('rollback')).to match([false, /no previous release/])
      expect(File.readlink(current)).to eq("#{server}/releases/1")
      expect(releases).to eq(['1'])
    end
  end
end
