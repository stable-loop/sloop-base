# frozen_string_literal: true

require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"
require "yaml"

class CLITest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  EXECUTABLE = File.join(ROOT, "exe", "sloop-base")

  def setup
    @directory = Dir.mktmpdir("sloop-base-test")
    @bin = File.join(@directory, "bin")
    FileUtils.mkdir_p(@bin)
    rails = File.join(@bin, "rails")
    File.write(rails, <<~RUBY)
      #!#{RbConfig.ruby}
      require "fileutils"
      require "json"
      File.write("rails-args.json", JSON.generate(ARGV))
      exit 1 if ENV["FAIL_RAILS"]
      FileUtils.mkdir_p(File.join(ARGV[1], "config"))
      FileUtils.mkdir_p(File.join(ARGV[1], "app/assets/stylesheets"))
      FileUtils.mkdir_p(File.join(ARGV[1], "public"))
      File.write(File.join(ARGV[1], ".gitignore"), ENV.fetch("GITIGNORE_CONTENT", "/log"))
      File.write(File.join(ARGV[1], "Gemfile"), ENV.fetch("GEMFILE_CONTENT", "source 'https://rubygems.org'"))
      File.write(File.join(ARGV[1], "config", "routes.rb"), "Rails.application.routes.draw do\nend\n")
      File.write(File.join(ARGV[1], "config", "application.rb"),
                 "Bundler.require(*Rails.groups)\nmodule Example\n  class Application < Rails::Application\n" \
                 "    config.load_defaults 8.0\n  end\nend\n")
      File.write(File.join(ARGV[1], "app/assets/stylesheets/application.scss"), "")
      File.write(File.join(ARGV[1], "package.json"), JSON.generate("scripts" => {
        "build:css:compile" => "sass input:output",
        "watch:css" => "sass --ext scss"
      }))
    RUBY
    FileUtils.chmod(0o755, rails)
    bundle = File.join(@bin, "bundle")
    File.write(bundle, <<~RUBY)
      #!#{RbConfig.ruby}
      require "json"
      File.write("bundle-args.json", JSON.generate(ARGV))
      exit 1 if ENV["FAIL_BUNDLE"]
    RUBY
    FileUtils.chmod(0o755, bundle)
    File.symlink(EXECUTABLE, File.join(@bin, "sloop-base"))
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def run_cli(*args, **env)
    Open3.capture3({ "PATH" => "#{@bin}#{File::PATH_SEPARATOR}#{ENV.fetch("PATH")}" }.merge(env),
                   RbConfig.ruby, EXECUTABLE, *args, chdir: @directory)
  end

  def test_new_creates_application_without_running_skeleton
    _, stderr, status = run_cli("new", "example_app")
    assert status.success?, stderr
    assert_includes stderr, "Cred[:db_user]"
    assert_includes stderr, "Cred[:db_pass]"
    assert_includes stderr, "'cred'"
    credentials = YAML.safe_load(stderr.split("\n\n", 2).last.split("\n\nOnce", 2).first)
    assert_equal({ "db_user" => "postgres", "db_pass" => "postgres" }, credentials.fetch("development"))
    assert_equal "example_app", credentials.fetch("production").fetch("db_user")
    assert_match(/\A[a-zA-Z0-9]{24}\z/, credentials.fetch("production").fetch("db_pass"))
    assert_match(/Once the credentials are configured.*\n\n  rails db:create\n  rails s\n\z/, stderr)
    assert_equal ["new", "example_app", "-d", "postgresql", "--skip-docker", "--skip-kamal",
                  "--skip-ci", "-j", "importmap", "-c", "bootstrap"],
                 JSON.parse(File.read(File.join(@directory, "rails-args.json")))
    assert_equal "/log\n.idea/\n", File.read(File.join(@directory, "example_app", ".gitignore"))
    gemfile = File.read(File.join(@directory, "example_app", "Gemfile"))
    assert_includes gemfile, "gem \"sloop-base\", require: \"sloop/base\"\n"
    assert_includes gemfile, <<~GEMFILE
      # STABLE LOOP GEMS
      # gem "sloop-base", path: "../sloop-base", require: "sloop/base"
      gem "sloop-base", github: "stable-loop/sloop-base", require: "sloop/base"
      # gem "sloop-ops", path: "../sloop-ops"
      gem "sloop-ops", github: "stable-loop/sloop-ops"
      # gem "sloop-auth", path: "../sloop-auth", require: "sloop/auth"
      gem "sloop-auth", github: "stable-loop/sloop-auth", require: "sloop/auth"
      # gem "sloop-pack", path: "../sloop-pack"
      gem "sloop-pack", github: "stable-loop/sloop-pack"
      # gem "sloop-data", path: "../sloop-data"
      gem "sloop-data", github: "stable-loop/sloop-data"

      group :development, :test do
        # gem "sloop-dev", path: "../sloop-dev", require: "sloop/dev"
        gem "sloop-dev", github: "stable-loop/sloop-dev", require: "sloop/dev"
      end

      # Third-party gems
    GEMFILE
    assert gemfile.end_with?("\n\n")
    assert_equal ["install"], JSON.parse(File.read(File.join(@directory, "example_app", "bundle-args.json")))
    assert_equal "Rails.application.routes.draw do\nend\n",
                 File.read(File.join(@directory, "example_app", "config/routes.rb"))
    refute_includes File.read(File.join(@directory, "example_app", "app/assets/stylesheets/application.scss")),
                    "@import 'sloop_base/docs';"
    refute File.exist?(File.join(@directory, "example_app", "config/features.yml"))

    template = File.read(File.join(ROOT, "lib", "sloop", "base", "templates", "database.yml"))
    database = File.read(File.join(@directory, "example_app", "config", "database.yml"))
    assert_equal template.gsub("__APP_NAME__", "example_app"), database
    %w[development test production production_cache production_queue production_cable].each do |suffix|
      assert_includes database, "database: example_app_#{suffix}"
    end
    refute File.exist?(File.join(@directory, "example_app", "config", "application.yml"))
    application = File.read(File.join(@directory, "example_app", "config", "application.rb"))
    refute_includes application, 'require "sloop/base"'
    refute_includes application, "config.time_zone = ::App[:time_zone]"
    package = JSON.parse(File.read(File.join(@directory, "example_app", "package.json")))
    assert_equal({ "build:css:compile" => "sass input:output", "watch:css" => "sass --ext scss" },
                 package.fetch("scripts"))
    refute File.exist?(File.join(@directory, "example_app", "public", "desktop-1280x720.webp"))
    refute File.exist?(File.join(@directory, "example_app", "public", "mobile-435x900.webp"))
  end

  def test_existing_idea_rule_is_not_duplicated
    _, stderr, status = run_cli("new", "example", "GITIGNORE_CONTENT" => ".idea/\n")
    assert status.success?, stderr
    assert_equal ".idea/\n", File.read(File.join(@directory, "example", ".gitignore"))
  end

  def test_gemfile_with_trailing_newline_is_preserved
    _, stderr, status = run_cli("new", "example", "GEMFILE_CONTENT" => "gem 'rails'\n")
    assert status.success?, stderr
    gemfile = File.read(File.join(@directory, "example", "Gemfile"))
    assert gemfile.start_with?("gem 'rails'\n\ngem \"sloop-base\", require: \"sloop/base\"\n")
    assert gemfile.end_with?("\n\n")
  end

  def test_invalid_arguments_do_not_run_rails
    [[], ["new"], ["new", "../example"], ["new", "example", "extra"], ["other", "example"],
     ["init", "example"]].each do |args|
      _, stderr, status = run_cli(*args)
      refute status.success?
      assert_includes stderr, "Usage:"
      refute File.exist?(File.join(@directory, "rails-args.json"))
    end
  end

  def test_existing_application_is_not_modified
    FileUtils.mkdir_p(File.join(@directory, "example"))
    _, stderr, status = run_cli("new", "example")
    refute status.success?
    assert_includes stderr, "already exists"
    refute File.exist?(File.join(@directory, "rails-args.json"))
  end

  def test_dangling_symlink_is_not_overwritten
    File.symlink("missing", File.join(@directory, "example"))
    _, stderr, status = run_cli("new", "example")
    refute status.success?
    assert_includes stderr, "already exists"
    refute File.exist?(File.join(@directory, "rails-args.json"))
  end

  def test_rails_failure_is_reported
    _, stderr, status = run_cli("new", "example", "FAIL_RAILS" => "1")
    refute status.success?
    assert_includes stderr, "rails new failed"
    refute File.exist?(File.join(@directory, "example"))
  end

  def test_bundle_failure_is_reported
    _, stderr, status = run_cli("new", "example", "FAIL_BUNDLE" => "1")
    refute status.success?
    assert_includes stderr, "bundle install failed in example"
    refute_includes stderr, "'cred'"
    assert_equal ["install"], JSON.parse(File.read(File.join(@directory, "example", "bundle-args.json")))
  end

  def test_bash_function_changes_directory_after_success
    script = 'source "$1"; sloop-base new example; result=$?; printf "STATUS=%s\nPWD=%s\n" "$result" "$PWD"'
    stdout, stderr, status = Open3.capture3(
      { "PATH" => "#{@bin}#{File::PATH_SEPARATOR}#{ENV.fetch("PATH")}", "CDPATH" => "/" },
      "bash", "-c", script, "bash", File.join(ROOT, "lib", "sloop", "base", "sloop-base.bash"),
      chdir: @directory
    )
    assert status.success?, stderr
    assert_includes stdout, "STATUS=0\nPWD=#{@directory}/example\n"
    assert_includes stderr, "'cred'"
  end

  def test_bash_function_stays_in_directory_after_failure
    script = 'source "$1"; sloop-base new example; result=$?; printf "STATUS=%s\nPWD=%s\n" "$result" "$PWD"'
    stdout, stderr, status = Open3.capture3(
      { "PATH" => "#{@bin}#{File::PATH_SEPARATOR}#{ENV.fetch("PATH")}", "FAIL_RAILS" => "1" },
      "bash", "-c", script, "bash", File.join(ROOT, "lib", "sloop", "base", "sloop-base.bash"),
      chdir: @directory
    )
    assert status.success?, stderr
    assert_includes stdout, "STATUS=1\nPWD=#{@directory}\n"
    assert_includes stderr, "rails new failed"
    refute_includes stderr, "'cred'"
  end

  def test_executable_and_template_are_packaged
    spec = Gem::Specification.load(File.join(ROOT, "sloop-base.gemspec"))
    assert_includes spec.executables, "sloop-base"
    assert_includes spec.files, "exe/sloop-base"
    assert_includes spec.files, "exe/sloop-base-sync-package-metadata"
    assert_includes spec.files, "lib/sloop/base/templates/database.yml"
    assert_includes spec.files, "lib/sloop/base/sloop-base.bash"
    assert_includes spec.files, "templates/application.yml"
    assert_includes spec.files, "templates/public/desktop-1280x720.webp"
    assert_includes spec.files, "templates/public/mobile-435x900.webp"
  end
end
