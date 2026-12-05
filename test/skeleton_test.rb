# frozen_string_literal: true

require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"

class SkeletonTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  EXECUTABLE = File.join(ROOT, "exe/sloop-base")

  def setup
    @directory = Dir.mktmpdir("sloop-base-skeleton")
    %w[config app/views/layouts app/views/pwa app/assets/stylesheets app/assets/images public].each do |path|
      FileUtils.mkdir_p(File.join(@directory, path))
    end
    write("config/application.rb", "Bundler.require(*Rails.groups)\nmodule Example\n  class Application < Rails::Application\n" \
                                  "    config.load_defaults 8.0\n  end\nend\n")
    write("config/routes.rb", "Rails.application.routes.draw do\n  # root 'example#index'\nend\n")
    write("app/views/layouts/application.html.erb", "existing layout")
    write("app/views/layouts/application.html.haml", "custom Haml layout")
    write("app/views/pwa/manifest.json.erb", "existing manifest")
    write("app/assets/stylesheets/application.bootstrap.scss", "@import 'bootstrap';\n")
    write("package.json", JSON.generate("scripts" => {
      "build:css:compile" => "sass input:output",
      "watch:css" => "sass --ext scss"
    }))
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def write(path, content)
    File.write(File.join(@directory, path), content)
  end

  def read(path)
    File.read(File.join(@directory, path))
  end

  def run_skeleton
    Open3.capture3(RbConfig.ruby, EXECUTABLE, "skeleton", chdir: @directory)
  end

  def test_installs_skeleton_without_overwriting_existing_files_and_is_idempotent
    write("config/pricing.yml", "custom: '111'\n")
    write("app/assets/images/nav_dark.png", "custom image")
    _, stderr, status = run_skeleton
    assert status.success?, stderr
    assert_equal "custom: '111'\n", read("config/pricing.yml")
    assert_equal "custom image", read("app/assets/images/nav_dark.png")
    assert File.file?(File.join(@directory, "app/assets/images/nav_light.png"))
    refute File.exist?(File.join(@directory, "app/views/layouts/application.html.erb"))
    refute File.exist?(File.join(@directory, "app/views/pwa/manifest.json.erb"))
    assert_equal "custom Haml layout", read("app/views/layouts/application.html.haml")
    routes = read("config/routes.rb")
    assert_includes routes, 'root "pages#landing"'
    assert_includes routes, 'root "pages#dashboard", as: :authenticated_root'
    assert_includes routes, 'get :about, to: "pages#about"'
    assert_includes routes, 'get :pricing, to: "pages#pricing"'
    assert_includes routes, 'get :downloads, to: "pages#downloads"'
    assert_includes routes, 'get "/docs", to: "docs#index", as: :docs'
    assert_includes routes, 'get "/docs/:page", to: "docs#show", as: :docs_page'
    assert_includes routes, 'get "manifest" => "rails/pwa#manifest", as: :pwa_manifest'
    assert_includes routes, 'get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }'
    assert_includes routes, 'get "/locale/:id" => "locale#switch"'
    package = read("package.json")
    assert_includes package, "bundle show sloop-base"
    package_data = JSON.parse(package)
    refute package_data.fetch("scripts").key?("preinstall")
    refute package_data.fetch("scripts").key?("sync:metadata")
    stylesheet = read("app/assets/stylesheets/application.bootstrap.scss")
    assert_includes stylesheet, "@import 'sloop_base/docs';"
    assert_includes read("config/application.rb"), 'require "sloop/base"'
    assert_includes read("config/application.rb"), "config.time_zone = ::App[:time_zone]"
    assert_equal File.read(File.join(ROOT, "templates", "application.yml")), read("config/application.yml")
    assert File.file?(File.join(@directory, "public", "desktop-1280x720.webp"))
    assert File.file?(File.join(@directory, "public", "mobile-435x900.webp"))
    _, stderr, status = run_skeleton
    assert status.success?, stderr
    assert_equal routes, read("config/routes.rb")
    assert_equal package, read("package.json")
    assert_equal stylesheet, read("app/assets/stylesheets/application.bootstrap.scss")
  end

  def test_missing_pricing_config_is_installed
    _, stderr, status = run_skeleton
    assert status.success?, stderr
    assert_equal File.read(File.join(ROOT, "templates/config/pricing.yml")), read("config/pricing.yml")
  end

  def test_generic_docs_route_is_added_without_duplicating_symbolic_index_route
    write("config/routes.rb", "Rails.application.routes.draw do\n  get :docs, to: \"docs#index\"\nend\n")

    _, stderr, status = run_skeleton

    assert status.success?, stderr
    routes = read("config/routes.rb")
    assert_equal 1, routes.lines.count { |line| line.include?("docs#index") }
    assert_includes routes, 'get "/docs/:page", to: "docs#show", as: :docs_page'
  end

  def test_preserves_existing_package_metadata_scripts
    package = JSON.parse(read("package.json"))
    package.fetch("scripts")["preinstall"] = "custom preinstall"
    package.fetch("scripts")["sync:metadata"] = "custom metadata sync"
    write("package.json", JSON.generate(package))

    _, stderr, status = run_skeleton

    assert status.success?, stderr
    scripts = JSON.parse(read("package.json")).fetch("scripts")
    assert_equal "custom preinstall", scripts.fetch("preinstall")
    assert_equal "custom metadata sync", scripts.fetch("sync:metadata")
  end

  def test_missing_routes_fails_without_modifying_application
    FileUtils.rm(File.join(@directory, "config/routes.rb"))
    _, stderr, status = run_skeleton
    refute status.success?
    assert_includes stderr, "Routes file not found"
    assert_equal "existing layout", read("app/views/layouts/application.html.erb")
  end

  def test_existing_backup_file_is_left_untouched
    write("app/views/layouts/application.html.erb.sloop-base-backup", "backup")
    _, stderr, status = run_skeleton
    assert status.success?, stderr
    refute File.exist?(File.join(@directory, "app/views/layouts/application.html.erb"))
    assert_equal "backup", read("app/views/layouts/application.html.erb.sloop-base-backup")
  end

  def test_missing_bootstrap_setup_is_reported
    FileUtils.rm(File.join(@directory, "package.json"))
    FileUtils.rm(File.join(@directory, "app/assets/stylesheets/application.bootstrap.scss"))
    _, stderr, status = run_skeleton
    assert status.success?, stderr
    assert_includes stderr, "package.json not found"
    assert_includes stderr, "application SCSS not found"
  end

  def test_required_engine_resources_are_packaged
    spec = Gem::Specification.load(File.join(ROOT, "sloop-base.gemspec"))
    %w[
      app/views/pages/dashboard.html.haml app/views/pages/pricing.html.haml
      app/services/features.rb config/locales/en/pages/pricing.yml
      config/locales/es/pages/pricing.yml templates/config/pricing.yml
      app/views/layouts/application.html.haml
      app/views/pwa/manifest.json.haml app/views/pwa/service-worker.js.erb
      app/assets/javascripts/controllers/config/theme_controller.js
      config/initializers/locale.rb config/importmap.rb
      templates/application.yml
      templates/public/desktop-1280x720.webp templates/public/mobile-435x900.webp
    ].each { |path| assert_includes spec.files, path }
  end
end
