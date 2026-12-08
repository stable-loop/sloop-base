# frozen_string_literal: true

require "fileutils"
require "minitest/autorun"
require "pathname"
require "tmpdir"

module Rails
  class << self
    attr_accessor :root
  end
end unless defined?(Rails)

require_relative "../app/services/features"

class FeaturesTest < Minitest::Test
  def setup
    @root = Pathname.new(Dir.mktmpdir("sloop-base-features"))
    FileUtils.mkdir_p(@root.join("config"))
    File.write(@root.join("config", "pricing.yml"), <<~YAML)
      plans:
        visitors: {}
        registered: {}
        subscribed: {}
      features:
        menu: '10x'
    YAML
  end

  def teardown
    Rails.root = nil
    FileUtils.remove_entry(@root)
  end

  def test_config_maps_feature_states
    Rails.root = @root
    assert_equal [["menu", %i[available unavailable coming_soon]]], Features.config
  end

  def test_config_reads_monthly_plan_prices
    Rails.root = @root
    File.write(@root.join("config", "pricing.yml"), <<~YAML)
      plans:
        client:
          monthly: 0
        venue:
          monthly: 7.95
      features:
        menu: '11'
    YAML

    assert_equal({ "client" => { "monthly" => 0 }, "venue" => { "monthly" => 7.95 } }, Features.plans)
    assert_equal [["menu", %i[available available]]], Features.config
  end

  def test_config_supports_more_than_three_plans
    Rails.root = @root
    File.write(@root.join("config", "pricing.yml"), <<~YAML)
      plans:
        client: {}
        venue: {}
        partner: {}
        enterprise: {}
      features:
        menu: '101x'
    YAML

    assert_equal 4, Features.plans.length
    assert_equal [["menu", %i[available unavailable available coming_soon]]], Features.config
  end

  def test_plans_preserve_no_cumulative_metadata
    Rails.root = @root
    File.write(@root.join("config", "pricing.yml"), <<~YAML)
      plans:
        independent:
          no_cumulative: true
        standard: {}
      features:
        menu: '11'
    YAML

    assert_equal({ "independent" => { "no_cumulative" => true }, "standard" => {} }, Features.plans)
  end
end
