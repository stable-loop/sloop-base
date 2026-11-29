# frozen_string_literal: true

require "fileutils"
require "json"

module Sloop
  module Base
    class Skeleton
      ROOT = File.expand_path("../../..", __dir__)
      ROUTES = [
        [<<~RUBY.chomp, /^\s*root\b/],
            if defined?(Devise) && Devise.mappings.key?(:user)
              authenticated :user do
                root "docs#index", as: :authenticated_root
              end
            end
            root "docs#landing"
        RUBY
        ['get :about, to: "docs#about"', /^\s*get\s+:about\b/],
        ['get :pricing, to: "docs#pricing"', /^\s*get\s+:pricing\b/],
        ['get :downloads, to: "docs#downloads"', /^\s*get\s+:downloads\b/],
        ['get :docs, to: "docs#index"', /^\s*get\s+:docs\b/],
        ['get "/locale/:id" => "locale#switch"', /^\s*get\s+["']\/locale\/:id["']/],
        ['get "manifest" => "rails/pwa#manifest", as: :pwa_manifest', /^\s*get\s+["']manifest["']/],
        ['get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }', /^\s*get\s+["']service-worker["']/]
      ].freeze
      SASS_GEM_PATH = '$(bundle show sloop-base 2>/dev/null || printf ../sloop-base)/app/assets/stylesheets'
      SASS_LOAD_PATH = "--load-path=#{SASS_GEM_PATH}"
      PACKAGE_SCRIPTS = {
        "sync:metadata" => "bundle exec sloop-base-sync-package-metadata",
        "preinstall" => "bundle exec sloop-base-sync-package-metadata"
      }.freeze

      def self.run
        host = Dir.pwd
        routes_path = File.join(host, "config/routes.rb")
        abort "Routes file not found: #{routes_path}" unless File.file?(routes_path)
        routes = File.read(routes_path)
        additions = ROUTES.reject { |_, pattern| routes.match?(pattern) }.map do |route, _|
          route.lines.map { |line| "  #{line}" }.join.rstrip
        end
        updated = routes.sub(/\nend\s*\z/, "\n#{additions.join("\n")}\nend\n") unless additions.empty?
        abort "Could not find the Rails routes block in #{routes_path}" if updated == routes || (!additions.empty? && updated.nil?)

        configure_application_files(host)

        features = File.join(host, "config/features.yml")
        FileUtils.cp(File.join(ROOT, "templates/config/features.yml"), features) unless File.exist?(features)
        %w[nav_dark.png nav_light.png].each do |name|
          destination = File.join(host, "app/assets/images", name)
          next if File.file?(destination) && File.size(destination).positive?

          FileUtils.mkdir_p(File.dirname(destination))
          FileUtils.cp(File.join(ROOT, "app/assets/images", name), destination)
        end
        %w[app/views/layouts/application.html.erb app/views/pwa/manifest.json.erb].each do |path|
          original = File.join(host, path)
          next unless File.file?(original)

          FileUtils.rm(original)
          puts "Removed #{path}"
        end
        File.write(routes_path, updated) if updated

        package_path = File.join(host, "package.json")
        if File.file?(package_path)
          package = JSON.parse(File.read(package_path))
          scripts = package.fetch("scripts", {})
          PACKAGE_SCRIPTS.each { |name, command| scripts[name] = command }
          if scripts["build:css:compile"] && !scripts["build:css:compile"].include?(SASS_LOAD_PATH)
            scripts["build:css:compile"] += " #{SASS_LOAD_PATH}"
          elsif !scripts["build:css:compile"]
            warn "Warning: configure the Sass load path for sloop-base in package.json"
          end
          if scripts["watch:css"] && !scripts["watch:css"].include?(SASS_GEM_PATH)
            scripts["watch:css"] = scripts["watch:css"].sub("--ext scss", "--watch \"#{SASS_GEM_PATH}\" --ext scss")
          end
          serialized_package = "#{JSON.pretty_generate(package)}\n"
          File.write(package_path, serialized_package) if File.read(package_path) != serialized_package
        else
          warn "Warning: package.json not found; configure Bootstrap and the Sass load path for sloop-base"
        end

        stylesheet = Dir[File.join(host, "app/assets/stylesheets/application*.scss")].first
        if stylesheet
          content = File.read(stylesheet)
          unless content.include?("@import 'sloop_base/docs';")
            File.write(stylesheet, "#{content.rstrip}\n@import 'sloop_base/docs';\n")
          end
        else
          warn "Warning: application SCSS not found; import 'sloop_base/docs' in your stylesheet"
        end
        puts "Configured sloop-base skeleton in #{host}"
        0
      rescue SystemCallError, JSON::ParserError => e
        warn "Error: #{e.message}"
        1
      end

      def self.configure_application_files(host)
        application_config = File.join(host, "config/application.yml")
        copy_template("application.yml", application_config)

        application = File.join(host, "config/application.rb")
        if File.file?(application)
          content = File.read(application)
          content = content.gsub(/^require "prun\/app"$/, 'require "sloop/base"')
          unless content.include?('require "sloop/base"')
            content = content.sub(/^(Bundler\.require.*\n)/, "\\1require \"sloop/base\"\n")
          end
          content = content.gsub(/^[ \t]*config\.time_zone =.*$/, "    config.time_zone = ::App[:time_zone]")
          unless content.include?("config.time_zone = ::App[:time_zone]")
            content = content.sub(/(^[ \t]*config\.load_defaults.*\n)/, "\\1    config.time_zone = ::App[:time_zone]\n")
          end
          File.write(application, content) if File.read(application) != content
        end

        %w[desktop-1280x720.webp mobile-435x900.webp].each do |name|
          destination = File.join(host, "public", name)
          next if File.file?(destination) && File.size(destination).positive?

          FileUtils.mkdir_p(File.dirname(destination))
          FileUtils.cp(File.join(ROOT, "templates/public", name), destination)
        end
      end

      def self.copy_template(relative_path, destination)
        return if File.exist?(destination)

        FileUtils.mkdir_p(File.dirname(destination))
        FileUtils.cp(File.join(ROOT, "templates", relative_path), destination)
      end
    end
  end
end
