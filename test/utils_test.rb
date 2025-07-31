# frozen_string_literal: true

require_relative 'test_helper.rb'
require_relative '../lib/utils'

class UtilsTest < Minitest::Test
  def test_extract_title_with_simple_string
    data = { 'dct:title' => 'Test Dataset' }
    assert_equal 'Test Dataset', DenverGeospatial::Utils.extract_title(data)
  end

  def test_extract_title_with_hash_value
    data = { 'dct:title' => { '@value' => 'Test Dataset' } }
    assert_equal 'Test Dataset', DenverGeospatial::Utils.extract_title(data)
  end

  def test_extract_title_fallback_to_title_key
    data = { 'title' => 'Test Dataset' }
    assert_equal 'Test Dataset', DenverGeospatial::Utils.extract_title(data)
  end

  def test_extract_description_with_simple_string
    data = { 'dct:description' => 'A test dataset description' }
    assert_equal 'A test dataset description', DenverGeospatial::Utils.extract_description(data)
  end

  def test_extract_description_with_hash_value
    data = { 'dct:description' => { '@value' => 'A test dataset description' } }
    assert_equal 'A test dataset description', DenverGeospatial::Utils.extract_description(data)
  end

  def test_extract_date_with_valid_date_string
    data = '2024-07-30'
    result = DenverGeospatial::Utils.extract_date(data)
    assert_equal Date.new(2024, 7, 30), result
  end

  def test_extract_date_with_hash_value
    data = { '@value' => '2024-07-30' }
    result = DenverGeospatial::Utils.extract_date(data)
    assert_equal Date.new(2024, 7, 30), result
  end

  def test_extract_date_with_invalid_date
    data = 'invalid-date'
    result = DenverGeospatial::Utils.extract_date(data)
    assert_nil result
  end

  def test_extract_date_with_nil
    result = DenverGeospatial::Utils.extract_date(nil)
    assert_nil result
  end

  def test_extract_publisher_with_simple_string
    data = { 'dct:publisher' => 'Test Publisher' }
    assert_equal 'Test Publisher', DenverGeospatial::Utils.extract_publisher(data)
  end

  def test_extract_publisher_with_hash_foaf_name
    data = { 'dct:publisher' => { 'foaf:name' => 'Test Publisher' } }
    assert_equal 'Test Publisher', DenverGeospatial::Utils.extract_publisher(data)
  end

  def test_extract_publisher_with_hash_name
    data = { 'dct:publisher' => { 'name' => 'Test Publisher' } }
    assert_equal 'Test Publisher', DenverGeospatial::Utils.extract_publisher(data)
  end

  def test_extract_publisher_with_no_publisher
    data = {}
    assert_equal 'Unknown', DenverGeospatial::Utils.extract_publisher(data)
  end

  def test_extract_themes_with_array
    data = { 'dcat:theme' => ['theme1', 'theme2'] }
    assert_equal ['theme1', 'theme2'], DenverGeospatial::Utils.extract_themes(data)
  end

  def test_extract_themes_with_single_value
    data = { 'dcat:theme' => 'single_theme' }
    assert_equal ['single_theme'], DenverGeospatial::Utils.extract_themes(data)
  end

  def test_extract_themes_with_hash_objects
    data = { 'dcat:theme' => [{ '@id' => 'theme1' }, { '@id' => 'theme2' }] }
    assert_equal ['theme1', 'theme2'], DenverGeospatial::Utils.extract_themes(data)
  end

  def test_extract_keywords_with_array
    data = { 'dcat:keyword' => ['keyword1', 'keyword2'] }
    assert_equal ['keyword1', 'keyword2'], DenverGeospatial::Utils.extract_keywords(data)
  end

  def test_extract_keywords_with_single_value
    data = { 'dcat:keyword' => 'single_keyword' }
    assert_equal ['single_keyword'], DenverGeospatial::Utils.extract_keywords(data)
  end

  def test_extract_spatial_with_string
    data = { 'dct:spatial' => 'Denver, CO' }
    assert_equal 'Denver, CO', DenverGeospatial::Utils.extract_spatial(data)
  end

  def test_extract_spatial_with_hash
    data = { 'dct:spatial' => { '@id' => 'Denver, CO' } }
    assert_equal 'Denver, CO', DenverGeospatial::Utils.extract_spatial(data)
  end

  def test_extract_spatial_with_nil
    data = {}
    assert_nil DenverGeospatial::Utils.extract_spatial(data)
  end

  def test_extract_format_with_simple_string
    dist = { 'dct:format' => 'csv' }
    assert_equal 'CSV', DenverGeospatial::Utils.extract_format(dist)
  end

  def test_extract_format_with_hash_value
    dist = { 'dct:format' => { '@value' => 'csv' } }
    assert_equal 'csv', DenverGeospatial::Utils.extract_format(dist)
  end

  def test_extract_download_url_with_simple_string
    dist = { 'dcat:downloadURL' => 'https://example.com/data.csv' }
    assert_equal 'https://example.com/data.csv', DenverGeospatial::Utils.extract_download_url(dist)
  end

  def test_extract_download_url_with_hash_value
    dist = { 'dcat:downloadURL' => { '@value' => 'https://example.com/data.csv' } }
    assert_equal 'https://example.com/data.csv', DenverGeospatial::Utils.extract_download_url(dist)
  end

  def test_extract_file_size_with_simple_value
    dist = { 'dcat:byteSize' => 12345 }
    assert_equal 12345, DenverGeospatial::Utils.extract_file_size(dist)
  end

  def test_extract_file_size_with_hash_value
    dist = { 'dcat:byteSize' => { '@value' => 12345 } }
    assert_equal 12345, DenverGeospatial::Utils.extract_file_size(dist)
  end

  def test_extract_distributions_with_empty_data
    data = {}
    result = DenverGeospatial::Utils.extract_distributions(data)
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

    result = DenverGeospatial::Utils.extract_distributions(data)

    assert_equal 1, result.length
    distribution = result.first

    assert_equal 'CSV', distribution[:format]
    assert_equal 'https://example.com/data.csv', distribution[:download_url]
    assert_equal 12345, distribution[:file_size]
    assert_equal 'text/csv', distribution[:media_type]
  end
end
