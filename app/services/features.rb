# frozen_string_literal: true

require "yaml"

class Features
  STATUS = {
    "0" => :unavailable,
    "1" => :available,
    "x" => :coming_soon
  }.freeze

  class << self
    def load_configuration = YAML.load_file(Rails.root.join("config/pricing.yml"))
    def plans = load_configuration.fetch("plans")

    def config
      load_configuration.fetch("features").map do |feature, availability|
        [feature, availability.chars.map { |status| STATUS.fetch(status) }]
      end
    end
  end
end
