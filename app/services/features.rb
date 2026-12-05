require "yaml"

class Features
  STATUS = {
    "0" => :unavailable,
    "1" => :available,
    "x" => :coming_soon
  }.freeze

  def self.config
    features = YAML.load_file(Rails.root.join("config/features.yml"))
    return [] unless features.is_a?(Hash)

    features.map do |feat, availability|
      [feat, availability.to_s.chars.map { |status| STATUS.fetch(status) }]
    end
  end
end
