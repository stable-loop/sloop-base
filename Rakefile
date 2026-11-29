# frozen_string_literal: true

require "fileutils"
require_relative "lib/sloop/base/version"

desc "Build and publish the gem to RubyGems"
task :release do
  gem_path = File.join(__dir__, "sloop-base-#{Sloop::Base::VERSION}.gem")
  begin
    Dir.chdir(__dir__) do
      sh "gem", "build", "sloop-base.gemspec"
      sh "gem", "push", File.basename(gem_path)
    end
  ensure
    FileUtils.rm_f(gem_path)
  end
end
