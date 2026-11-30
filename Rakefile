# frozen_string_literal: true

require "fileutils"
require_relative "lib/sloop/base/version"

desc "Build and publish the gem to RubyGems"
task :release, [:version] do |_, args|
  version = args[:version] || Sloop::Base::VERSION.sub(/(\d+)\z/) { ($1.to_i + 1).to_s }

  version_path = File.join(__dir__, "lib/sloop/base/version.rb")
  version_source = File.read(version_path)
  escaped_version = version.dump[1...-1]
  updated_version = version_source.sub(/^(\s*VERSION = ")[^"]+(".*)$/) do
    "#{Regexp.last_match(1)}#{escaped_version}#{Regexp.last_match(2)}"
  end
  File.write(version_path, updated_version)

  gem_filename = File.basename("sloop-base-#{version}.gem")
  gem_path = File.join(__dir__, gem_filename)
  begin
    Dir.chdir(__dir__) do
      sh "git", "add", "-u"
      sh "gem", "build", "sloop-base.gemspec"
      sh "git", "commit", "-m", "Release v#{version}"
      sh "git", "push", "origin", "main"
      sh "gem", "push", gem_filename
    end
  ensure
    FileUtils.rm_f(gem_path)
  end
end
