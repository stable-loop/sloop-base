# frozen_string_literal: true

Rails.application.config.after_initialize do |app|
  app_locale_files = Dir[app.config.root.join("config/locales/**/*.yml")]
  prioritize_app_locales = ->(paths) do
    paths.reject { |path| app_locale_files.include?(path.to_s) } + app_locale_files
  end

  app.config.i18n.load_path = prioritize_app_locales.call(app.config.i18n.load_path)
  I18n.load_path = prioritize_app_locales.call(I18n.load_path)
  I18n.backend.reload!
  I18n.default_locale = :es
end
