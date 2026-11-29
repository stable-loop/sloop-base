# frozen_string_literal: true

require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"
require_relative "../lib/sloop/base/version"

class ReleaseTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def setup
    @directory = Dir.mktmpdir("sloop-base-release-test")
    bin = File.join(@directory, "bin")
    FileUtils.mkdir_p(bin)
    gem = File.join(bin, "gem")
    File.write(gem, <<~RUBY)
      #!#{RbConfig.ruby}
      require "json"
      File.open(ENV.fetch("GEM_LOG"), "a") { |file| file.puts JSON.generate([Dir.pwd, *ARGV]) }
      exit 1 if ENV["FAIL_BUILD"] && ARGV.first == "build"
    RUBY
    FileUtils.chmod(0o755, gem)
    @env = {
      "PATH" => "#{bin}#{File::PATH_SEPARATOR}#{ENV.fetch("PATH")}",
      "GEM_LOG" => File.join(@directory, "gem.log")
    }
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def run_release(env = {})
    Open3.capture3(@env.merge(env), RbConfig.ruby, "-S", "rake", "-f",
                   File.join(ROOT, "Rakefile"), "release", chdir: @directory)
  end

  def calls
    File.readlines(@env.fetch("GEM_LOG")).map { |line| JSON.parse(line) }
  end

  def test_builds_and_pushes_current_version_from_project_directory
    _, stderr, status = run_release
    assert status.success?, stderr
    assert_equal [
      [ROOT, "build", "sloop-base.gemspec"],
      [ROOT, "push", "sloop-base-#{Sloop::Base::VERSION}.gem"]
    ], calls
  end

  def test_does_not_push_if_build_fails
    _, stderr, status = run_release("FAIL_BUILD" => "1")
    refute status.success?
    assert_includes stderr, "Command failed"
    assert_equal [[ROOT, "build", "sloop-base.gemspec"]], calls
  end
end
