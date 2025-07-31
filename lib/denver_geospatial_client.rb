# frozen_string_literal: true

require 'faraday'
require 'json'
require 'date'
require_relative 'utils'

module DenverGeospatial
  # Client for interacting with Denver's Open Data API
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

    # Search for datasets with optional filters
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

    def search_datasets_with_retry(query:, format: nil, updated_within_days: nil, limit: 20, retries: 3)
      attempt = 0
      begin
        search_datasets(query: query, format: format, updated_within_days: updated_within_days, limit: limit)
      rescue => e
        attempt += 1
        if attempt <= retries && e.message.include?("API Error: 5") # Retry on 5xx errors
          sleep(2 ** attempt) # Exponential backoff: 2s, 4s, 8s
          retry
        else
          raise e
        end
      end
    end

    # Get detailed information about a specific dataset
    def get_dataset_info(dataset_id)
      # In DCAT-AP format, we need to search and find the specific dataset
      # For now, we'll search with the ID as the query
      datasets = search_datasets(query: dataset_id, limit: 100)
      dataset = datasets.find { |d| d[:id] == dataset_id || d[:title].include?(dataset_id) }

      return nil unless dataset

      # Return full dataset information
      dataset
    end

    # Download a dataset in the specified format
    def download_dataset(dataset_id, format: nil)
      dataset = get_dataset_info(dataset_id)
      return { error: "Dataset not found: #{dataset_id}" } unless dataset

      distributions = dataset[:distributions]
      return { error: "No download options available for dataset: #{dataset_id}" } if distributions.empty?

      # Find the requested format or use fallback priority
      distribution = find_best_distribution(distributions, format)
      return { error: "Format '#{format}' not available for dataset: #{dataset_id}" } unless distribution

      {
        dataset_id: dataset_id,
        title: dataset[:title],
        format: distribution[:format],
        download_url: distribution[:download_url],
        file_size: distribution[:file_size],
        description: dataset[:description]
      }
    end

    private
  end
end
