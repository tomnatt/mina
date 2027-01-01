# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'deploy', type: :rake do
  before do
    load_default_config
  end

  describe 'deploy:force_unlock' do
    it 'deploy force_unlock' do
      expect { invoke_all }.to output(output_file('deploy_force_unlock')).to_stdout
    end
  end

  describe 'deploy:link_shared_paths' do
    it 'deploy link_shared_paths' do
      Mina::Configuration.instance.set(:shared_dirs, ['tmp/cache'])
      Mina::Configuration.instance.set(:shared_files, ['config/database.yml'])

      expect { invoke_all }.to output(output_file('deploy_link_shared_paths')).to_stdout
    end
  end

  describe 'deploy:cleanup' do
    it 'deploy cleanup' do
      expect { invoke_all }.to output(output_file('deploy_cleanup')).to_stdout
    end
  end

  describe 'rollback' do
    it 'rollback' do
      expect { invoke_all }.to output(output_file('rollback')).to_stdout
    end
  end

  describe 'setup' do
    it 'setup' do
      Mina::Configuration.instance.set(:repository, 'git@github.com:mina-deploy/mina.git')
      Mina::Configuration.instance.set(:shared_dirs, ['log', 'tmp/cache'])
      Mina::Configuration.instance.set(:shared_files, ['config/database.yml'])

      expect { invoke_all }.to output(output_file('setup')).to_stdout
    end
  end
end
