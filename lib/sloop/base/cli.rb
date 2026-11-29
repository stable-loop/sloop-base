# frozen_string_literal: true

require "securerandom"
require_relative "skeleton"

module Sloop
  module Base
    class CLI
      def self.run(args)
        return Skeleton.run if args == ["skeleton"]

        unless args.length == 2 && args.first == "new" && args.last.match?(/\A[a-zA-Z][a-zA-Z0-9_-]*\z/)
          warn "Usage: sloop-base new app_name | sloop-base skeleton"
          return 1
        end

        app_name = args.last
        if File.exist?(app_name) || File.symlink?(app_name)
          warn "Error: #{app_name} already exists"
          return 1
        end

        unless system("rails", "new", app_name, "-d", "postgresql", "--skip-docker", "--skip-kamal",
                      "--skip-ci", "-j", "importmap", "-c", "bootstrap")
          warn "Error: rails new failed"
          return 1
        end

        gitignore = File.join(app_name, ".gitignore")
        content = File.exist?(gitignore) ? File.read(gitignore) : ""
        unless content.lines.any? { |line| line.chomp == ".idea/" }
          content += "\n" unless content.empty? || content.end_with?("\n")
          File.write(gitignore, "#{content}.idea/\n")
        end

        template = File.read(File.join(__dir__, "templates", "database.yml"))
        File.write(File.join(app_name, "config", "database.yml"), template.gsub("__APP_NAME__", app_name))

        gemfile = File.join(app_name, "Gemfile")
        gemfile_content = File.read(gemfile)
        gemfile_content += "\n" unless gemfile_content.empty? || gemfile_content.end_with?("\n")
        File.write(gemfile, "#{gemfile_content}gem \"sloop-base\", require: \"sloop/base\"\n")

        unless Dir.chdir(app_name) { Skeleton.run }.zero?
          warn "Error: failed to configure sloop-base skeleton in #{app_name}"
          return 1
        end

        unless system("bundle", "install", chdir: app_name)
          warn "Error: bundle install failed in #{app_name}"
          return 1
        end

        warn <<~WARNING
          Warning: create the credentials Cred[:db_user] and Cred[:db_pass] using the console command 'cred':

          development:
            db_user: postgres
            db_pass: postgres

          production:
            db_user: #{app_name}
            db_pass: #{SecureRandom.alphanumeric(24)}

          Once the credentials are configured, create the database and start the server:

            rails db:create
            rails s
        WARNING
        0
      rescue SystemCallError => e
        warn "Error: #{e.message}"
        1
      end
    end
  end
end
