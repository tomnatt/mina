# frozen_string_literal: true

lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

tasks = File.expand_path('tasks', __dir__)
$LOAD_PATH.unshift(tasks) unless $LOAD_PATH.include?(tasks)

require 'mina/version'

Gem::Specification.new do |spec|
  spec.name = 'mina'
  spec.version = Mina::VERSION
  spec.summary = 'Blazing fast application deployment tool.'
  spec.description = 'Blazing fast application deployment tool.'
  spec.authors = ['Stjepan Hadjić']
  spec.email = ['stjepan.hadjic@infinum.co']
  spec.homepage = 'https://github.com/mina-deploy/mina'
  spec.files = `git ls-files -- bin data lib tasks CHANGELOG.md LICENSE README.md`.split("\n")
  spec.executables = Dir['bin/*'].map { |f| File.basename(f) }
  spec.licenses = ['MIT']
  spec.require_paths = ['lib', 'tasks']
  spec.required_ruby_version = '>= 3.3'

  spec.add_dependency 'rake'
  spec.metadata['rubygems_mfa_required'] = 'true'
end
