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
    @project_dir = File.join(@directory, "project")
    FileUtils.mkdir_p(File.join(@project_dir, "lib/sloop/base"))
    FileUtils.cp(File.join(ROOT, "Rakefile"), @project_dir)
    FileUtils.cp(File.join(ROOT, "lib/sloop/base/version.rb"), File.join(@project_dir, "lib/sloop/base"))
    @version = Sloop::Base::VERSION
    bin = File.join(@directory, "bin")
    FileUtils.mkdir_p(bin)
    gem = File.join(bin, "gem")
    File.write(gem, <<~RUBY)
      #!#{RbConfig.ruby}
      require "json"
      File.open(ENV.fetch("COMMAND_LOG"), "a") { |file| file.puts JSON.generate(["gem", Dir.pwd, *ARGV]) }
      File.write(ENV.fetch("GEM_ARTIFACT"), "built") if ARGV.first == "build"
      exit 1 if ENV["FAIL_BUILD"] && ARGV.first == "build"
      exit 1 if ENV["FAIL_PUSH"] && ARGV.first == "push"
    RUBY
    FileUtils.chmod(0o755, gem)
    git = File.join(bin, "git")
    File.write(git, <<~RUBY)
      #!#{RbConfig.ruby}
      require "json"
      File.open(ENV.fetch("COMMAND_LOG"), "a") { |file| file.puts JSON.generate(["git", Dir.pwd, *ARGV]) }
      exit 1 if ENV["FAIL_GIT"] == ARGV.first
    RUBY
    FileUtils.chmod(0o755, git)
    @env = {
      "PATH" => "#{bin}#{File::PATH_SEPARATOR}#{ENV.fetch("PATH")}",
      "COMMAND_LOG" => File.join(@directory, "commands.log")
    }
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def run_release(version = "1.0.2", env = {})
    release_version = version || next_version
    @artifact = File.join(@project_dir, "sloop-base-#{release_version}.gem")
    rake_args = version ? ["release[#{version}]"] : ["release"]
    Open3.capture3(@env.merge(env, "GEM_ARTIFACT" => @artifact), RbConfig.ruby, "-S", "rake", "-f",
                   File.join(@project_dir, "Rakefile"), *rake_args, chdir: @directory)
  end

  def next_version
    @version.sub(/(\d+)\z/) { ($1.to_i + 1).to_s }
  end

  def calls
    File.readlines(@env.fetch("COMMAND_LOG")).map { |line| JSON.parse(line) }
  end

  def test_updates_version_builds_commits_pushes_and_removes_artifact
    _, stderr, status = run_release
    assert status.success?, stderr
    assert_equal [
      ["git", @project_dir, "add", "lib/sloop/base/version.rb"],
      ["gem", @project_dir, "build", "sloop-base.gemspec"],
      ["git", @project_dir, "commit", "-m", "Release v1.0.2"],
      ["git", @project_dir, "push", "origin", "main"],
      ["gem", @project_dir, "push", "sloop-base-1.0.2.gem"]
    ], calls
    assert_includes File.read(File.join(@project_dir, "lib/sloop/base/version.rb")), 'VERSION = "1.0.2"'
    refute File.exist?(@artifact)
  end

  def test_does_not_push_if_build_fails
    _, stderr, status = run_release("1.0.2", "FAIL_BUILD" => "1")
    refute status.success?
    assert_includes stderr, "Command failed"
    assert_equal [
      ["git", @project_dir, "add", "lib/sloop/base/version.rb"],
      ["gem", @project_dir, "build", "sloop-base.gemspec"]
    ], calls
    refute File.exist?(@artifact)
  end

  def test_stops_before_publishing_if_git_push_fails_and_removes_artifact
    _, stderr, status = run_release("1.0.2", "FAIL_GIT" => "push")
    refute status.success?
    assert_includes stderr, "Command failed"
    assert_equal [
      ["git", @project_dir, "add", "lib/sloop/base/version.rb"],
      ["gem", @project_dir, "build", "sloop-base.gemspec"],
      ["git", @project_dir, "commit", "-m", "Release v1.0.2"],
      ["git", @project_dir, "push", "origin", "main"]
    ], calls
    refute File.exist?(@artifact)
  end

  def test_removes_gem_if_gem_push_fails
    _, stderr, status = run_release("1.0.2", "FAIL_PUSH" => "1")
    refute status.success?
    assert_includes stderr, "Command failed"
    assert_equal "gem", calls.last.first
    assert_equal ["push", "sloop-base-1.0.2.gem"], calls.last.drop(2)
    refute File.exist?(@artifact)
  end

  def test_increments_the_last_version_number_when_omitted
    _, stderr, status = run_release(nil)
    assert status.success?, stderr
    expected_version = next_version
    assert_equal [
      ["git", @project_dir, "add", "lib/sloop/base/version.rb"],
      ["gem", @project_dir, "build", "sloop-base.gemspec"],
      ["git", @project_dir, "commit", "-m", "Release v#{expected_version}"],
      ["git", @project_dir, "push", "origin", "main"],
      ["gem", @project_dir, "push", "sloop-base-#{expected_version}.gem"]
    ], calls
    assert_includes File.read(File.join(@project_dir, "lib/sloop/base/version.rb")),
                    "VERSION = \"#{expected_version}\""
    refute File.exist?(@artifact)
  end
end
