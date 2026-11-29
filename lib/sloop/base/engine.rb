# frozen_string_literal: true

require "rails/engine"
require "haml-rails"
require "nokogiri"
require_relative "../../../app/helpers/sloop/base/application_helper"
require_relative "../../../app/controllers/concerns/sloop/base/localization"

module Sloop
  module Base
    class Engine < ::Rails::Engine
      initializer "sloop_base.importmap", before: "importmap" do |app|
        next unless app.config.respond_to?(:importmap)

        app.config.importmap.paths << root.join("config/importmap.rb")
        app.config.importmap.cache_sweepers << root.join("app/assets/javascripts")
      end

      initializer "sloop_base.load_locales" do |app|
        app.config.i18n.load_path += Dir[root.join("config/locales/**/*.yml")]
      end

      initializer "sloop_base.helpers" do
        ActiveSupport.on_load(:action_controller) do
          helper Sloop::Base::ApplicationHelper
          include Sloop::Base::Localization
        end
      end
    end
  end
end
