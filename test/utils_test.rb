# frozen_string_literal: true

require_relative 'test_helper.rb'
require_relative '../lib/utils'

class UtilsTest < Minitest::Test
  include DenverGeospatial::Utils

  def test_extract_title_with_simple_string
    data = { 'dct:title' => 'Test Dataset' }
    assert_equal 'Test Dataset', extract_title(data)
  end

  def test_extract_title_with_hash_value
    data = { 'dct:title' => { '@value' => 'Test Dataset' } }
    assert_equal 'Test Dataset', extract_title(data)
  end

  def test_extract_title_fallback_to_title_key
    data = { 'title' => 'Test Dataset' }
    assert_equal 'Test Dataset', extract_title(data)
  end

  def test_extract_description_with_simple_string
    data = { 'dct:description' => 'A test dataset description' }
    assert_equal 'A test dataset description', extract_description(data)
  end

  def test_extract_description_with_hash_value
    data = { 'dct:description' => { '@value' => 'A test dataset description' } }
    assert_equal 'A test dataset description', extract_description(data)
  end

  def test_extract_date_with_valid_date_string
    data = '2024-07-30'
    result = extract_date(data)
    assert_equal Date.new(2024, 7, 30), result
  end

  def test_extract_date_with_hash_value
    data = { '@value' => '2024-07-30' }
    result = extract_date(data)
    assert_equal Date.new(2024, 7, 30), result
  end

  def test_extract_date_with_invalid_date
    data = 'invalid-date'
    result = extract_date(data)
    assert_nil result
  end

  def test_extract_date_with_nil
    result = extract_date(nil)
    assert_nil result
  end

  def test_extract_publisher_with_simple_string
    data = { 'dct:publisher' => 'Test Publisher' }
    assert_equal 'Test Publisher', extract_publisher(data)
  end

  def test_extract_publisher_with_hash_foaf_name
    data = { 'dct:publisher' => { 'foaf:name' => 'Test Publisher' } }
    assert_equal 'Test Publisher', extract_publisher(data)
  end

  def test_extract_publisher_with_hash_name
    data = { 'dct:publisher' => { 'name' => 'Test Publisher' } }
    assert_equal 'Test Publisher', extract_publisher(data)
  end

  def test_extract_publisher_with_no_publisher
    data = {}
    assert_equal 'Unknown', extract_publisher(data)
  end

  def test_extract_themes_with_array
    data = { 'dcat:theme' => ['theme1', 'theme2'] }
    assert_equal ['theme1', 'theme2'], extract_themes(data)
  end

  def test_extract_themes_with_single_value
    data = { 'dcat:theme' => 'single_theme' }
    assert_equal ['single_theme'], extract_themes(data)
  end

  def test_extract_themes_with_hash_objects
    data = { 'dcat:theme' => [{ '@id' => 'theme1' }, { '@id' => 'theme2' }] }
    assert_equal ['theme1', 'theme2'], extract_themes(data)
  end

  def test_extract_keywords_with_array
    data = { 'dcat:keyword' => ['keyword1', 'keyword2'] }
    assert_equal ['keyword1', 'keyword2'], extract_keywords(data)
  end

  def test_extract_keywords_with_single_value
    data = { 'dcat:keyword' => 'single_keyword' }
    assert_equal ['single_keyword'], extract_keywords(data)
  end

  def test_extract_spatial_with_string
    data = { 'dct:spatial' => 'Denver, CO' }
    assert_equal 'Denver, CO', extract_spatial(data)
  end

  def test_extract_spatial_with_hash
    data = { 'dct:spatial' => { '@id' => 'Denver, CO' } }
    assert_equal 'Denver, CO', extract_spatial(data)
  end

  def test_extract_spatial_with_nil
    data = {}
    assert_nil extract_spatial(data)
  end

  def test_extract_format_with_simple_string
    dist = { 'dct:format' => 'csv' }
    assert_equal 'CSV', extract_format(dist)
  end

  def test_extract_format_with_hash_value
    dist = { 'dct:format' => { '@value' => 'csv' } }
    assert_equal 'csv', extract_format(dist)
  end

  def test_extract_download_url_with_simple_string
    dist = { 'dcat:downloadURL' => 'https://example.com/data.csv' }
    assert_equal 'https://example.com/data.csv', extract_download_url(dist)
  end

  def test_extract_download_url_with_hash_value
    dist = { 'dcat:downloadURL' => { '@value' => 'https://example.com/data.csv' } }
    assert_equal 'https://example.com/data.csv', extract_download_url(dist)
  end

  def test_extract_file_size_with_simple_value
    dist = { 'dcat:byteSize' => 12345 }
    assert_equal 12345, extract_file_size(dist)
  end

  def test_extract_file_size_with_hash_value
    dist = { 'dcat:byteSize' => { '@value' => 12345 } }
    assert_equal 12345, extract_file_size(dist)
  end

  def test_extract_distributions_with_empty_data
    data = {}
    result = extract_distributions(data)
    assert_equal [], result
  end

  def test_extract_distributions_with_valid_distribution
    data = {
      'dcat:distribution' => [
        {
          'dct:format' => 'CSV',
          'dcat:downloadURL' => 'https://example.com/data.csv',
          'dcat:byteSize' => 12345,
          'dcat:mediaType' => 'text/csv'
        }
      ]
    }

    result = extract_distributions(data)

    assert_equal 1, result.length
    distribution = result.first

    assert_equal 'CSV', distribution[:format]
    assert_equal 'https://example.com/data.csv', distribution[:download_url]
    assert_equal 12345, distribution[:file_size]
    assert_equal 'text/csv', distribution[:media_type]
  end

  def test_parse_dcat_response_with_valid_data
    response_data = {
      "dcat:dataset" => [
        {
          "@type" => "dcat:Dataset",
          "@id" => "dataset1",
          "dct:title" => "Test Dataset",
          "dct:description" => "A test dataset",
          "dct:publisher" => "Test Publisher",
          "dcat:distribution" => []
        }
      ]
    }

    result = parse_dcat_response(response_data)

    assert_equal 1, result.length
    dataset = result.first
    assert_equal "dataset1", dataset[:id]
    assert_equal "Test Dataset", dataset[:title]
    assert_equal "A test dataset", dataset[:description]
  end

  def test_parse_dataset_with_full_data
    dataset_data = {
      "@id" => "dataset1",
      "dct:title" => "Test Dataset",
      "dct:description" => "A test dataset",
      "dct:modified" => "2024-07-30",
      "dct:publisher" => "Test Publisher",
      "dcat:theme" => ["theme1"],
      "dcat:keyword" => ["keyword1"],
      "dcat:distribution" => []
    }

    result = parse_dataset(dataset_data)

    assert_equal "dataset1", result[:id]
    assert_equal "Test Dataset", result[:title]
    assert_equal "A test dataset", result[:description]
    assert_equal Date.new(2024, 7, 30), result[:modified]
    assert_equal "Test Publisher", result[:publisher]
    assert_equal ["theme1"], result[:themes]
    assert_equal ["keyword1"], result[:keywords]
  end

  def test_filter_by_format
    datasets = [
      { distributions: [{ format: "CSV" }, { format: "JSON" }] },
      { distributions: [{ format: "PDF" }] },
      { distributions: [{ format: "GEOJSON" }] }
    ]

    result = filter_by_format(datasets, "CSV")
    assert_equal 1, result.length

    result = filter_by_format(datasets, "json")
    assert_equal 1, result.length
  end

  def test_filter_by_updated_date
    old_date = Date.today - 100
    recent_date = Date.today - 5

    datasets = [
      { modified: recent_date },
      { modified: old_date },
      { modified: nil }
    ]

    result = filter_by_updated_date(datasets, 30)
    assert_equal 1, result.length
    assert_equal recent_date, result.first[:modified]
  end

  def test_format_search_results
    datasets = [
      {
        id: "dataset1",
        title: "Test Dataset",
        description: "A very long description that should be truncated when displayed",
        modified: Date.new(2024, 7, 30),
        publisher: "Test Publisher",
        distributions: [{ format: "CSV" }, { format: "JSON" }],
        themes: ["theme1", "theme2"],
        keywords: ["keyword1", "keyword2", "keyword3"]
      }
    ]

    result = format_search_results(datasets)

    assert_equal 1, result.length
    formatted = result.first

    assert_equal "dataset1", formatted[:id]
    assert_equal "Test Dataset", formatted[:title]
    assert_equal "2024-07-30", formatted[:modified]
    assert_equal ["CSV", "JSON"], formatted[:available_formats]
    assert_equal 2, formatted[:download_count]
  end

  def test_find_best_distribution_with_exact_match
    distributions = [
      { format: "PDF" },
      { format: "CSV" },
      { format: "JSON" }
    ]

    result = find_best_distribution(distributions, "CSV")
    assert_equal "CSV", result[:format]
  end

  def test_find_best_distribution_with_priority_fallback
    distributions = [
      { format: "PDF" },
      { format: "GEOJSON" },
      { format: "XLSX" }
    ]

    result = find_best_distribution(distributions, nil)
    assert_equal "GEOJSON", result[:format]  # Should pick GeoJSON over PDF/XLSX
  end

  def test_truncate_description_short_text
    text = "Short description"
    result = truncate_description(text, 50)
    assert_equal text, result
  end

  def test_truncate_description_long_text
    text = "This is a very long description that should be truncated because it exceeds the maximum length limit"
    result = truncate_description(text, 50)
    assert_equal "This is a very long description that should be tru...", result
  end
end
