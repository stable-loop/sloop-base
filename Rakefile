# frozen_string_literal: true

require_relative "lib/sloop/base/version"

desc "Build and publish the gem to RubyGems"
task :release do
  Dir.chdir(__dir__) do
    sh "gem", "build", "sloop-base.gemspec"
    sh "gem", "push", "sloop-base-#{Sloop::Base::VERSION}.gem"
  end
end
