# frozen_string_literal: true

require "json"
require "yaml"

module Sloop
  module Base
    module PackageMetadata
      PACKAGE_METADATA = {
        %w[name] => "tag",
        %w[version] => "version",
        %w[description] => "summary",
        %w[desktopName] => "name",
        %w[author name] => "developer",
        %w[author email] => "email",
        %w[build appId] => "id",
        %w[build productName] => "name"
      }.freeze

      def self.run(root = Dir.pwd)
        package_path = File.join(root, "package.json")
        application_config_path = File.join(root, "config/application.yml")
        application_config = YAML.safe_load_file(application_config_path, aliases: false)
        settings = application_config.fetch("shared", application_config)
        package = JSON.parse(File.read(package_path))

        PACKAGE_METADATA.each do |package_path_keys, application_key|
          package_value = package_path_keys[0...-1].reduce(package) { |current, key| current.fetch(key) }
          package_value[package_path_keys.last] = settings.fetch(application_key)
        end

        serialized_package = "#{JSON.pretty_generate(package)}\n"
        File.write(package_path, serialized_package) if File.read(package_path) != serialized_package
        puts "Synchronized package metadata from #{application_config_path}"
      end
    end
  end
end
