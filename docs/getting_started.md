# Setting up a project

Let's deploy a project using Mina.

## Step 0: Configure server

Your server needs to be properly configured for mina to work. Requirements:
- SSH public/private key pair set up
- deploy user to have access to folders where you want to install the application
- installed git
- installed ruby (some ruby manager recommended rbenv/rvm/chruby)
- installed bundler (2.1 or newer)

The machine you deploy from needs Ruby 3.3 or newer. See the [readme](../README.md#installation) for how to install Mina.

## Step 1: Create a config/deploy.rb

In your project, type `bundle exec mina init` to create a sample of this file.

    $ bundle exec mina init
    -----> Created ./config/deploy.rb

This is just a Rake file with tasks! See [How to write your own tasks](writing_your_own_tasks.md) for
more info on what *deploy.rb* is. You will want to at least configure your
server:

``` ruby
# config/deploy.rb
set :user, 'username'
set :domain, 'your.server.com'
set :deploy_to, '/var/www/flipstack.com'
...
```
**Notes:** You may be using a ruby versioning tool (rbenv or RVM) to manage ruby and gems. If you are using one of them, don't forget to uncomment these settings:
```
...
require 'mina/bundler'
require 'mina/rails'
require 'mina/git'
# require 'mina/rbenv'  # for rbenv support. (https://rbenv.org)
# require 'mina/rvm'    # for rvm support. (https://rvm.io)
...
```
``` ruby
...
task :remote_environment do
  # If you're using rbenv, use this to load the rbenv environment.
  # Be sure to commit your .ruby-version or .rbenv-version to your repository.
  # invoke :'rbenv:load'

  # For those using RVM, use this to load an RVM version@gemset.
  # invoke :'rvm:use', 'ruby-3.4.13@default'
end
...
```

## Step 2: Run `mina setup`

Back at your computer, do `bundle exec mina setup` to set up the folder structure in `deploy_to` path.
This will connect to your server via SSH and create the right directories.

    $ bundle exec mina setup
    -----> Setting up /var/www/flipstack.com

## Step 3: Deploy!

Use `bundle exec mina deploy` to run the `deploy` task defined in *config/deploy.rb*.

    $ bundle exec mina deploy
    -----> Creating a temporary build path
           ...
           Lots of things happening...
           ...
    -----> Done. Deployed version 1

## Step 4: Considerations after first deploy

If you changed `shared_files` and `shared_dirs` in your `deploy.rb` you have to run `bundle exec mina setup` again. This ensures all needed folders are created.
