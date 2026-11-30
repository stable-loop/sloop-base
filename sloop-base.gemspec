# frozen_string_literal: true

require_relative "lib/sloop/base/version"

Gem::Specification.new do |spec|
  spec.name = "sloop-base"
  spec.version = Sloop::Base::VERSION
  spec.authors = ["Jorge Lebrijo"]
  spec.email = ["jlebrijo@gmail.com"]
  spec.summary = "Shared Rails application configuration and credentials helpers"
  spec.description = "Provides the App and Cred helpers shared by Stableloop applications."
  spec.homepage = "https://github.com/jlebrijo/sloop-base"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir.chdir(__dir__) do
    Dir["app/**/*", "config/**/*", "exe/*", "lib/**/*", "templates/**/*", "README.md", "LICENSE"].select { |path| File.file?(path) }
  end
  spec.bindir = "exe"
  spec.executables = ["sloop-base", "sloop-base-sync-package-metadata"]
  spec.require_paths = ["lib"]
  spec.add_dependency "railties", ">= 7.0"
  spec.add_dependency "haml-rails"
  spec.add_dependency "nokogiri"
  spec.add_dependency "pagy", "~> 43.8.0"
end
