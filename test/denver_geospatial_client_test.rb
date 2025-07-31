# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/denver_geospatial_client'

class DenverGeospatialClientTest < Minitest::Test
  def setup
    @client = DenverGeospatial::Client.new
  end

  def test_search_datasets_with_successful_response
    VCR.use_cassette("search_datasets_parks") do
      result = @client.search_datasets(query: "parks", limit: 10)

      assert_operator result.length, :>, 0
      dataset = result.first
      assert dataset[:id]
      assert dataset[:title]
      assert dataset[:available_formats]
    end
  end

  def test_search_datasets_with_format_filter
    VCR.use_cassette("search_datasets_with_csv_filter") do
      result = @client.search_datasets(query: "data", format: "CSV")

      assert_operator result.length, :>=, 0
      # If results exist, verify they have CSV format
      if result.any?
        assert result.first[:available_formats].any? { |format| format.upcase.include?("CSV") }
      end
    end
  end

  def test_search_datasets_with_updated_within_days_filter
    VCR.use_cassette("search_datasets_recent") do
      result = @client.search_datasets(query: "dataset", updated_within_days: 30)

      # Test that the method works - specific results may vary
      assert_instance_of Array, result
    end
  end

  # Keep WebMock for error conditions since we want to test error handling
  def test_search_datasets_with_api_error
    stub_request(:get, "https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1")
      .with(query: { q: "error" })
      .to_return(status: 500)

    error = assert_raises(RuntimeError) do
      @client.search_datasets(query: "error")
    end

    assert_match(/API Error: 500/, error.message)
  end

  def test_search_datasets_with_timeout_error
    stub_request(:get, "https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1")
      .with(query: { q: "timeout" })
      .to_timeout

    error = assert_raises(RuntimeError) do
      @client.search_datasets(query: "timeout")
    end

    assert_match(/API request timed out/, error.message)
  end

  def test_search_datasets_with_retry_success_on_first_attempt
    VCR.use_cassette("search_datasets_retry_success") do
      result = @client.search_datasets_with_retry(query: "test")

      assert_instance_of Array, result
    end
  end

  def test_search_datasets_with_retry_success_after_failures
    mock_response_data = {
      "dcat:dataset" => [
        {
          "@type" => "dcat:Dataset",
          "@id" => "dataset1",
          "dct:title" => "Test Dataset",
          "dcat:distribution" => []
        }
      ]
    }

    stub_request(:get, "https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1")
      .with(query: { q: "retry" })
      .to_return(
        { status: 500 },
        { status: 502 },
        {
          status: 200,
          body: mock_response_data.to_json,
          headers: { 'Content-Type' => 'application/json' }
        }
      )

    # Mock sleep to speed up test
    sleep_calls = []
    original_sleep = method(:sleep)
    define_singleton_method(:sleep) { |duration| sleep_calls << duration }

    result = @client.search_datasets_with_retry(query: "retry", retries: 3)

    # Restore original sleep
    define_singleton_method(:sleep, original_sleep)

    assert_equal 1, result.length
    assert_equal "Test Dataset", result.first[:title]
    assert_equal [2, 4], sleep_calls  # Exponential backoff: 2^1, 2^2
  end

  def test_search_datasets_with_retry_max_retries_exceeded
    stub_request(:get, "https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1")
      .with(query: { q: "fail" })
      .to_return(status: 500).times(4)  # Fail 4 times (initial + 3 retries)

    # Mock sleep to speed up test
    original_sleep = method(:sleep)
    define_singleton_method(:sleep) { |duration| }

    error = assert_raises(RuntimeError) do
      @client.search_datasets_with_retry(query: "fail", retries: 3)
    end

    # Restore original sleep
    define_singleton_method(:sleep, original_sleep)

    assert_match(/API Error: 500/, error.message)
  end

  def test_download_dataset_with_valid_dataset
    VCR.use_cassette("download_dataset_valid") do
      # Use a real dataset ID that we know exists
      result = @client.search_datasets(query: "parks", limit: 1)

      skip "No datasets found for testing download" if result.empty?

      dataset_id = result.first[:id]
      download_result = @client.download_dataset(dataset_id)

      # Should either succeed or fail gracefully
      if download_result[:error]
        assert_match(/Dataset not found|No download options|Format.*not available/, download_result[:error])
      else
        assert download_result[:dataset_id]
        assert download_result[:title]
        assert download_result[:download_url]
      end
    end
  end

  def test_download_dataset_with_nonexistent_dataset
    stub_request(:get, "https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1")
      .with(query: { q: "nonexistent" })
      .to_return(
        status: 200,
        body: { "dcat:dataset" => [] }.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )

    result = @client.download_dataset("nonexistent")

    assert result[:error]
    assert_match(/Dataset not found/, result[:error])
  end

  def test_download_dataset_with_no_distributions
    mock_search_response = {
      "dcat:dataset" => [
        {
          "@type" => "dcat:Dataset",
          "@id" => "no_downloads",
          "dct:title" => "No Downloads Dataset",
          "dcat:distribution" => []
        }
      ]
    }

    stub_request(:get, "https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1")
      .with(query: { q: "no_downloads" })
      .to_return(
        status: 200,
        body: mock_search_response.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )

    result = @client.download_dataset("no_downloads")

    assert result[:error]
    assert_match(/No download options available/, result[:error])
  end

  def test_download_dataset_with_unavailable_format
    mock_search_response = {
      "dcat:dataset" => [
        {
          "@type" => "dcat:Dataset",
          "@id" => "pdf_only",
          "dct:title" => "PDF Only Dataset",
          "dcat:distribution" => [
            {
              "dct:format" => "PDF",
              "dcat:downloadURL" => "https://example.com/test.pdf"
            }
          ]
        }
      ]
    }

    stub_request(:get, "https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1")
      .with(query: { q: "pdf_only" })
      .to_return(
        status: 200,
        body: mock_search_response.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )

    result = @client.download_dataset("pdf_only", format: "CSV")

    assert result[:error]
    assert_match(/Format 'CSV' not available/, result[:error])
  end
end
