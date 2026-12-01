# frozen_string_literal: true

module Sloop
  module Base
    module ApplicationHelper
      def dark_mode? = cookies[:dark_mode] == "true"
      def nav_logo_by_mode = dark_mode? ? "nav_dark.png" : "nav_light.png"
      def yield_or_default(name)
        content_for?(name) ? Nokogiri::HTML(content_for(name)).text : t(name)
      end
      def time_version = Time.zone.now.strftime("%Y.%m.%d.%H%M.%S")
      def authentication_available?
        respond_to?(:user_signed_in?) && respond_to?(:new_user_session_path) &&
          respond_to?(:new_user_registration_path) && respond_to?(:destroy_user_session_path)
      end
      def sloop_pack_available? = Rails.root.join("config/packages/config.rb").file?
    end
  end
end
