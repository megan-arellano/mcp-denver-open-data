# frozen_string_literal: true

require 'faraday'
require 'json'
require 'date'
require_relative 'utils'

module DenverGeospatial
  # Client for interacting with Denver's Open Data API
  class Client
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

    def parse_dcat_response(response_data)
      datasets = []

      # Handle both Hash and Array responses
      data = response_data.is_a?(Hash) ? response_data["dcat:dataset"] : JSON.parse(response_data)["dcat:dataset"]

      # Look for datasets in various DCAT-AP structures
      # dataset_list = data['@graph'] || data['dataset'] || data['datasets'] || [data].flatten

      data.each do |item|
        next unless item.is_a?(Hash)
        next unless item['@type']&.include?('dcat:Dataset') || item['@type'] == 'Dataset'

        datasets << parse_dataset(item)
      end

      datasets
    end

    def parse_dataset(dataset_data)
      title = Utils.extract_title(dataset_data)
      description = Utils.extract_description(dataset_data)

      {
        id: dataset_data['@id'] || dataset_data['identifier'] || title.gsub(/\s+/, '_').downcase,
        title: title,
        description: description,
        modified: Utils.extract_date(dataset_data['dct:modified'] || dataset_data['modified']),
        publisher: Utils.extract_publisher(dataset_data),
        themes: Utils.extract_themes(dataset_data),
        keywords: Utils.extract_keywords(dataset_data),
        spatial: Utils.extract_spatial(dataset_data),
        distributions: Utils.extract_distributions(dataset_data)
      }
    end

    def filter_by_format(datasets, format)
      format_upper = format.upcase
      datasets.select do |dataset|
        dataset[:distributions].any? { |dist| dist[:format].include?(format_upper) }
      end
    end

    def filter_by_updated_date(datasets, days)
      cutoff_date = Date.today - days
      datasets.select do |dataset|
        dataset[:modified] && dataset[:modified] >= cutoff_date
      end
    end

    def format_search_results(datasets)
      datasets.map do |dataset|
        formats = dataset[:distributions].map { |d| d[:format] }.uniq.sort

        {
          id: dataset[:id],
          title: dataset[:title],
          description: truncate_description(dataset[:description]),
          modified: dataset[:modified]&.strftime('%Y-%m-%d'),
          publisher: dataset[:publisher],
          available_formats: formats,
          download_count: dataset[:distributions].size,
          themes: dataset[:themes].first(3), # Limit for readability
          keywords: dataset[:keywords].first(5) # Limit for readability
        }
      end
    end

    def find_best_distribution(distributions, requested_format)
      return distributions.first if distributions.size == 1

      if requested_format
        # Find exact match
        exact_match = distributions.find { |d| d[:format].upcase == requested_format.upcase }
        return exact_match if exact_match

        # Find partial match
        partial_match = distributions.find { |d| d[:format].upcase.include?(requested_format.upcase) }
        return partial_match if partial_match

        return nil # Requested format not found
      end

      # Use priority fallback: CSV -> GeoJSON -> JSON -> Shapefile -> Excel -> first available
      priority_formats = ['CSV', 'GEOJSON', 'JSON', 'SHAPEFILE', 'SHP', 'EXCEL', 'XLSX']

      priority_formats.each do |format|
        match = distributions.find { |d| d[:format].upcase.include?(format) }
        return match if match
      end

      # Return first available if no priority match
      distributions.first
    end

    def truncate_description(description, max_length = 200)
      return description if description.length <= max_length

      "#{description[0, max_length]}..."
    end
  end
end
