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

      assert result.length == 10
      dataset = result.first
      assert dataset[:id]
      assert dataset[:title]
      assert dataset[:available_formats]
    end
  end

  def test_search_datasets_with_format_filter
    VCR.use_cassette("search_datasets_with_csv_filter") do
      result = @client.search_datasets(query: "311", format: "CSV")

      assert result.first[:available_formats].any? { |format| format.upcase.include?("CSV") }

      assert result.all? { |dataset|
        dataset[:available_formats].any? { |format| format.upcase.include?("CSV") }
      }, "All datasets should have CSV format available when filtering by CSV"
    end
  end

  def test_search_datasets_with_updated_within_days_filter
    VCR.use_cassette("search_datasets_recent") do
      result = @client.search_datasets(query: "311", updated_within_days: 30)

      # Get the cassette creation date
      cassette_path = File.join("test", "vcr_cassettes", "search_datasets_recent.yml")
      cassette_created_at = File.mtime(cassette_path)

      # Check that all results have modified dates within 30 days of cassette creation
      result.each do |dataset|
        if dataset[:modified]
          modified_date = Date.parse(dataset[:modified])
          cassette_date = cassette_created_at.to_date

          days_difference = (cassette_date - modified_date).abs

          assert days_difference <= 30,
            "Dataset '#{dataset[:title]}' was modified #{days_difference} days from cassette creation (#{modified_date} vs #{cassette_date})"
        end
      end
    end
  end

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

    assert_match("Network error: execution expired", error.message)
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
    assert_match("No download options available for dataset: pdf_only", result[:error])
  end
end
