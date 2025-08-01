# frozen_string_literal: true

require 'faraday'
require 'json'
require 'date'
require_relative 'utils'

module DenverGeospatial
  class Client
    include Utils

    BASE_URL = 'https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1'

    def initialize
      @connection = Faraday.new do |faraday|
        faraday.request :url_encoded
        faraday.response :json
        faraday.adapter Faraday.default_adapter
        faraday.options.timeout = 3000
        faraday.options.open_timeout = 10
        faraday.headers['Accept'] = 'application/json'
        faraday.headers['User-Agent'] = 'MCP-Denver-Geospatial-Client/1.0'
      end
    end

    def search_datasets(query:, format: nil, updated_within_days: nil, limit: 20)
      params = { q: query }

      begin
        response = @connection.get(BASE_URL, params)
        raise "API Error: #{response.status}" unless response.success?

        datasets = parse_dcat_response(response.body)

        # Apply filters
        datasets = filter_by_format(datasets, format) if format
        datasets = filter_by_updated_date(datasets, updated_within_days) if updated_within_days
        datasets = datasets.first(limit)


        format_search_results(datasets)
      rescue Faraday::TimeoutError => e
        raise "API request timed out: #{e.message}"
      rescue Faraday::Error => e
        raise "Network error: #{e.message}"
      rescue => e
        raise "Unexpected error: #{e.message}"
      end
    end

    def download_dataset(dataset_id, format: nil)
      dataset = get_dataset_info(dataset_id)
      return { error: "No download options available for dataset: #{dataset_id}" } unless dataset

      # Find the requested format or use fallback priority
      distribution = find_best_distribution(dataset, format)

      return { error: "Format '#{format}' not available for dataset: #{dataset_id}" } unless distribution
      {
        dataset_id: dataset_id,
        title: dataset["dct:title"],
        format: distribution["dct:description"],
        download_url: distribution["dcat:accessURL"]["@id"],
        file_size: distribution[:file_size],
        description: dataset["dct:description"]
      }
    end

    private

    def get_dataset_info(dataset_id)
      params = { id: dataset_id }

      begin
        response = @connection.get(BASE_URL, params)
        raise "API Error: #{response.status}" unless response.success?

        dataset = response.body["dcat:dataset"][0]

      rescue Faraday::TimeoutError => e
        raise "API request timed out: #{e.message}"
      rescue Faraday::Error => e
        raise "Network error: #{e.message}"
      rescue => e
        raise "Unexpected error: #{e.message}"
      end
    end

  end
end
