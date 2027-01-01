# Mina

![mina](/docs/assets/images/mina.png?raw=true)

Really fast deployer and server automation tool.

## Which version should I use?

**This is a fork of Mina for Ruby 3.3 and newer.** It also supports Bundler 4, which the original does not.

| You have | Use |
|---|---|
| Ruby 3.3 or newer, and Bundler 2.1 or newer on the server | This fork |
| An older Ruby, or an older Bundler on the server | The [original project](https://github.com/mina-deploy/mina) |

This fork is not released on RubyGems. `gem install mina`, or `gem 'mina'` on its own in a `Gemfile`, gives you the original. See [Installation](#installation) for how to use this one.

Mina works really fast because it's a deploy Bash script generator. It
generates an entire procedure as a Bash script and runs it remotely in the
server.

Compare this to the likes of [Capistrano](https://github.com/capistrano/capistrano), where it opens an SSH connection and runs each command in sequence, Mina only creates a SSH session and sends *one* command.

Requirements
----------------

- Ruby 3.3 or newer on the machine you deploy from. Your server can run an older one.
- Bundler 2.1 or newer on the server, if you use `mina/bundler` or `mina/rails`. Bundler 4 is supported.

Installation
----------------

### In your application's Gemfile

Point Bundler at this repository:

```ruby
group :development do
  gem 'mina', github: 'tomnatt/mina', require: false
end
```

    $ bundle install

`Gemfile.lock` records the exact commit, so everyone on your team gets the same version. To move to a newer one, run `bundle update mina`.

Run Mina with `bundle exec`, so that you get this version and not another one you may have installed.

### Without a Gemfile

If your project doesn't use Bundler, build and install the gem yourself:

    $ git clone https://github.com/tomnatt/mina.git
    $ cd mina
    $ gem build mina.gemspec
    $ gem install ./mina-2.0.0.gem

You can then run `mina` directly, without `bundle exec`.

Usage
----------------

Create a sample `config/deploy.rb`, and edit it to match your server and repository:

    $ bundle exec mina init

Create the folders on your server. You only need to do this once, or when you change `shared_dirs` or `shared_files`:

    $ bundle exec mina setup

Then deploy:

    $ bundle exec mina deploy

Some other useful commands:

    $ bundle exec mina deploy --simulate   # print the script without running it
    $ bundle exec mina rollback            # go back to the previous release
    $ bundle exec mina -T                  # list all tasks

The [getting started guide](docs/getting_started.md) goes through this in more detail.

Differences from the original Mina
----------------

These are the changes in 2.0.0, compared with version 1.2.5 of the original. See also the [requirements](#requirements) above and the [changelog](CHANGELOG.md).

**Releases and rollback**

- `keep_releases` now includes the release being deployed. The original kept one more than you asked for. With the default of 5, the server keeps the live release and four older ones to roll back to. The first deploy after switching to this fork removes the extra release.
- Inside a `deploy` block, `deploy:cleanup` runs after the new release has launched, unless you invoke it inside an `on` block. A failed deploy no longer removes old releases, and a failed cleanup shows a warning instead of undoing the deploy.
- `setup` stops with an error if it can't create a folder. The original carried on and could report success.
- `rollback` stops with an error if there is no previous release. The original deleted the only release.
- If the first deploy fails while launching, the `current` symlink is removed instead of being left pointing at a deleted release.
- If several deploys start at the same moment, only one goes ahead. In the original, they could all get past the lock.

**Bundler**

- `bundle:install` saves its settings with `bundle config set --local` instead of passing `--without`, `--path` and `--deployment`, which Bundler 4 no longer accepts.
- `:bundle_options` is now empty by default, and is only for extra flags such as `--jobs 4`. If you set any of the three flags above in it, remove them and use `:bundle_withouts`, `:bundle_path` and `:bundle_deployment` instead.
- `:bundle_deployment` is a new setting, `true` by default. Set it to `false` to turn off Bundler's deployment mode.

**Rails**

- `rails:assets_precompile` also runs when your JavaScript, `package.json` or JavaScript lockfile changes. The paths it checks are in the new `:javascript_paths` setting.
- `rails:db_migrate` and `rails:assets_precompile` now stop with an error if you invoke them after a `deploy` block instead of inside it. The original only caught this if no deploy had run first.

**Git and SSH**

- A number after the colon in a repository address like `git@host:2222/app.git` is treated as part of the path, as Git does, and not as a port. To use a custom port, write `ssh://git@host:2222/app.git`.
- `mina/git` can be used without `mina/deploy` for `git:revision` and `git:ensure_pushed`.

**Custom deploy scripts**

- If you set your own `:deploy_script`, compare it with [`data/deploy.sh.erb`](data/deploy.sh.erb). Without the new `:cleanup` stage, old releases won't be removed, and the locking and failed launch fixes are in that file too.

Documentation
----------------

For quick start check out [Getting started guide](docs/getting_started.md)

For migrating your current 0.3.x deploy scripts, please look at the [migrating guide](docs/migrating.md)

For FAQ please visit the [faq](docs/faq.md)

If you are missing some plugins check the [3rd party plugins doc](docs/3rd_party_plugins.md)

For other documentation please visit the [docs](docs)

License
----------------

Released under the [MIT License](https://www.opensource.org/licenses/mit-license.php).

Credits
----------------

The original Mina project is maintained and sponsored by [Infinum](https://infinum.com).

You can reach us on twitter [Stef](https://twitter.com/_Beast_) & [Infinum](https://twitter.com/infinum).

© 2021 Infinum
