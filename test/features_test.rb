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
    File.write(@root.join("config", "features.yml"), "menu: '10x'\n")
  end

  def teardown
    Rails.root = nil
    FileUtils.remove_entry(@root)
  end

  def test_config_maps_feature_states
    Rails.root = @root
    assert_equal [["menu", %i[available unavailable coming_soon]]], Features.config
  end
end
