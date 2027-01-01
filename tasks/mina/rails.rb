# frozen_string_literal: true

require 'mina/deploy'
require 'mina/bundler'

set :rails_env, 'production'
set :bundle_prefix, -> { %(RAILS_ENV="#{fetch(:rails_env)}" #{fetch(:bundle_bin)} exec) }
set :rake, -> { "#{fetch(:bundle_prefix)} rake" }
set :rails, -> { "#{fetch(:bundle_prefix)} rails" }
set :compiled_asset_path, 'public/assets'
set :asset_dirs, ['vendor/assets/', 'app/assets/']
# Compared like :asset_dirs, but paths the app doesn't have are ignored instead of forcing a precompile
set :javascript_paths, [
  'app/javascript/', 'vendor/javascript/', 'package.json', 'yarn.lock', 'package-lock.json', 'pnpm-lock.yaml', 'bun.lock'
]
set :migration_dirs, ['db/migrate']

set :shared_dirs, fetch(:shared_dirs, []).push('log', 'tmp/cache', fetch(:compiled_asset_path))

desc 'Starts an interactive console.'
task :console do
  set :execution_mode, :exec
  in_path fetch(:current_path) do
    command %(#{fetch(:rails)} console)
  end
end

desc 'Tail log from server'
task :log do
  set :execution_mode, :exec
  in_path "#{fetch(:shared_path)}/log" do
    command %(tail -f #{fetch(:rails_env)}.log)
  end
end

namespace :rails do
  desc 'Migrate database'
  task :db_migrate do
    ensure!(:deploy_block, message: "Can't be run outside deploy do block. Please use mina 'rake[db_migrate]' instead")
    if fetch(:force_migrate)
      comment %(Migrating database)
      command %(#{fetch(:rake)} db:migrate)
    else
      command check_for_changes_script(
        at: fetch(:migration_dirs),
        skip: %(echo "-----> DB migrations unchanged; skipping DB migration"),
        changed: %(echo "-----> Migrating database"
          #{echo_cmd("#{fetch(:rake)} db:migrate")})
      ), quiet: true
    end
  end

  desc 'Create database'
  task :db_create do
    comment %(Creating database)
    command %(#{fetch(:rake)} db:create)
  end

  desc 'Rollback database'
  task :db_rollback do
    comment %(Rollbacking database)
    command %(#{fetch(:rake)} db:rollback)
  end

  desc 'Precompiles assets (skips if nothing has changed since the last release).'
  task :assets_precompile do
    ensure!(:deploy_block, message: "Can't be run outside deploy do block. Please use mina 'rake[assets_precompile]' instead")
    if fetch(:force_asset_precompile)
      comment %(Precompiling asset files)
      command %(#{fetch(:rake)} assets:precompile)
    else
      command check_for_changes_script(
        at: fetch(:asset_dirs),
        at_if_present: fetch(:javascript_paths),
        skip: %(echo "-----> Skipping asset precompilation"),
        changed: %(echo "-----> Precompiling asset files"
          #{echo_cmd "#{fetch(:rake)} assets:precompile"})
      ), quiet: true
    end
  end

  desc 'Clear older assets'
  task :assets_clean do
    comment %(Removing older assets)
    command %(#{fetch(:rake)} assets:clean)
  end

  desc 'DB schema load'
  task :db_schema_load do
    comment %(DB schema load)
    command %(#{fetch(:rake)} db:schema:load)
  end
end

# diff fails when a path is missing from both releases, which counts as a change unless ignore_missing is set
def unchanged_condition(path, ignore_missing: false)
  previous, current = "#{fetch(:current_path)}/#{path}", "./#{path}"
  diff = %(diff -qrN "#{previous}" "#{current}" 2>/dev/null)

  ignore_missing ? %({ { [ ! -e "#{previous}" ] && [ ! -e "#{current}" ]; } || #{diff}; }) : diff
end

def check_for_changes_script(options)
  conditions = options[:at].map { |path| unchanged_condition(path) }
  conditions += options.fetch(:at_if_present, []).map { |path| unchanged_condition(path, ignore_missing: true) }

  %(
    if #{conditions.join(' && ')}
    then
      #{options[:skip]}
    else
      #{options[:changed]}
    fi
  )
end

# Macro used later by :rails, :rake, etc
make_run_task = lambda { |name, example|
  task name, [:arguments] do |_, args|
    set :execution_mode, :exec

    arguments = args[:arguments]
    unless arguments
      puts %(You need to provide arguments. Try: mina "#{name}[#{example}]")
      exit 1
    end
    in_path fetch(:current_path) do
      command %(#{fetch(name)} #{arguments})
    end
  end
}

desc 'Execute a Rails command in the current deploy.'
make_run_task[:rails, 'console']

desc 'Execute a Rake command in the current deploy.'
make_run_task[:rake, 'db:migrate']
