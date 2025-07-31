# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/denver_geospatial_client'

class VCRTest < Minitest::Test
  def test_vcr_setup_works
    VCR.use_cassette("vcr_setup_test") do
      client = DenverGeospatial::Client.new
      result = client.search_datasets(query: "test", limit: 1)

      # Just verify that VCR can record and playback without errors
      assert_instance_of Array, result
    end
  end
end
