#!/usr/bin/env ruby

require 'bundler/setup'
require 'mcp-ruby-sdk'
require 'faraday'
require 'json'
require 'date'
require 'uri'

class DenverGeospatialServer
  BASE_URL = 'https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1'

  # Format priority for automatic selection
  FORMAT_PRIORITY = %w[CSV GeoJSON JSON Shapefile XLSX Excel KML].freeze

  def initialize
    @connection = Faraday.new do |faraday|
      faraday.request :url_encoded
      faraday.adapter Faraday.default_adapter
      faraday.options.timeout = 30
    end
  end

  def create_server
    server = MCP::Server.new(
      name: "denver-geospatial",
      version: "1.0.0",
      description: "Access Denver Geospatial Open Data portal datasets"
    )

    # Register search datasets tool
    server.add_tool(
      name: "search_datasets",
      description: "Search for datasets in the Denver Geospatial Open Data portal",
      input_schema: {
        type: "object",
        properties: {
          query: {
            type: "string",
            description: "Search query (e.g., 'grocery store', 'crime data', 'parks')"
          },
          format: {
            type: "string",
            description: "Filter by data format (CSV, GeoJSON, Shapefile, JSON, Excel, etc.)",
            enum: ["CSV", "GeoJSON", "Shapefile", "JSON", "Excel", "XLSX", "KML", "PDF"]
          },
          updated_within_days: {
            type: "integer",
            description: "Show only datasets updated within the last N days",
            minimum: 1
          },
          limit: {
            type: "integer",
            description: "Maximum number of results to return (default: 20)",
            minimum: 1,
            maximum: 100,
            default: 20
          }
        },
        required: ["query"]
      }
    ) do |params|
      search_datasets(params)
    end

    # Register download dataset tool
    server.add_tool(
      name: "download_dataset",
      description: "Download a specific dataset from the Denver Geospatial Open Data portal",
      input_schema: {
        type: "object",
        properties: {
          dataset_id: {
            type: "string",
            description: "The dataset identifier from search results"
          },
          format: {
            type: "string",
            description: "Preferred format to download (CSV, GeoJSON, Shapefile, etc.). If not specified, defaults to CSV or best available format"
          }
        },
        required: ["dataset_id"]
      }
    ) do |params|
      download_dataset(params)
    end

    server
  end

  private

  def search_datasets(params)
    query = params["query"]
    format_filter = params["format"]
    updated_within_days = params["updated_within_days"]
    limit = params["limit"] || 20

    begin
      # Fetch data from the DCAT API
      response = @connection.get(BASE_URL, { q: query })

      unless response.success?
        return {
          error: "API request failed with status #{response.status}: #{response.body}"
        }
      end

      data = JSON.parse(response.body)
      datasets = extract_datasets(data)

      # Apply filters
      if format_filter
        datasets = filter_by_format(datasets, format_filter)
      end

      if updated_within_days
        cutoff_date = Date.today - updated_within_days
        datasets = filter_by_update_date(datasets, cutoff_date)
      end

      # Limit results
      datasets = datasets.first(limit)

      # Format response
      {
        total_found: datasets.length,
        query: query,
        filters: {
          format: format_filter,
          updated_within_days: updated_within_days
        }.compact,
        datasets: datasets.map { |dataset| format_dataset_summary(dataset) }
      }

    rescue JSON::ParserError => e
      { error: "Failed to parse API response: #{e.message}" }
    rescue StandardError => e
      { error: "Search failed: #{e.message}" }
    end
  end

  def download_dataset(params)
    dataset_id = params["dataset_id"]
    preferred_format = params["format"]

    begin
      # First, we need to search for the dataset to get its details
      # Since the API doesn't provide direct dataset lookup by ID,
      # we'll extract the title from the ID and search for it
      search_query = extract_title_from_id(dataset_id)

      response = @connection.get(BASE_URL, { q: search_query })

      unless response.success?
        return {
          error: "API request failed with status #{response.status}: #{response.body}"
        }
      end

      data = JSON.parse(response.body)
      datasets = extract_datasets(data)

      # Find the specific dataset
      dataset = find_dataset_by_id(datasets, dataset_id)

      unless dataset
        return {
          error: "Dataset not found with ID: #{dataset_id}"
        }
      end

      # Get available distributions
      distributions = dataset["dcat:distribution"] || []

      if distributions.empty?
        return {
          error: "No download options available for this dataset"
        }
      end

      # Select the best distribution
      selected_distribution = select_best_distribution(distributions, preferred_format)

      unless selected_distribution
        available_formats = distributions.map { |d| get_format_from_distribution(d) }.compact.uniq
        return {
          error: "Requested format '#{preferred_format}' not available. Available formats: #{available_formats.join(', ')}"
        }
      end

      # Format the response
      {
        dataset_id: dataset_id,
        title: dataset["dct:title"],
        description: dataset["dct:description"],
        selected_format: get_format_from_distribution(selected_distribution),
        download_url: selected_distribution["dcat:downloadURL"],
        access_url: selected_distribution["dcat:accessURL"],
        file_size: selected_distribution["dcat:byteSize"],
        media_type: selected_distribution["dct:format"],
        all_available_formats: distributions.map { |d|
          {
            format: get_format_from_distribution(d),
            download_url: d["dcat:downloadURL"],
            access_url: d["dcat:accessURL"],
            media_type: d["dct:format"]
          }
        }.compact
      }

    rescue JSON::ParserError => e
      { error: "Failed to parse API response: #{e.message}" }
    rescue StandardError => e
      { error: "Download preparation failed: #{e.message}" }
    end
  end

  # Extract datasets from DCAT-AP JSON-LD response
  def extract_datasets(data)
    # The response contains a @graph array with datasets
    graph = data["@graph"] || []

    # Filter for datasets (dcat:Dataset type)
    graph.select do |item|
      types = Array(item["@type"])
      types.include?("dcat:Dataset")
    end
  end

  # Filter datasets by format availability
  def filter_by_format(datasets, format)
    datasets.select do |dataset|
      distributions = dataset["dcat:distribution"] || []
      distributions.any? do |dist|
        get_format_from_distribution(dist)&.downcase == format.downcase
      end
    end
  end

  # Filter datasets by update date
  def filter_by_update_date(datasets, cutoff_date)
    datasets.select do |dataset|
      modified = dataset["dct:modified"]
      next true unless modified # Include if no date available

      begin
        dataset_date = Date.parse(modified)
        dataset_date >= cutoff_date
      rescue Date::Error
        true # Include if date can't be parsed
      end
    end
  end

  # Format dataset for summary display
  def format_dataset_summary(dataset)
    distributions = dataset["dcat:distribution"] || []
    available_formats = distributions.map { |d| get_format_from_distribution(d) }.compact.uniq

    {
      id: generate_dataset_id(dataset),
      title: dataset["dct:title"],
      description: truncate_description(dataset["dct:description"]),
      publisher: dataset["dct:publisher"]&.dig("foaf:name"),
      modified: dataset["dct:modified"],
      themes: Array(dataset["dcat:theme"]).map { |t| t["rdfs:label"] }.compact,
      keywords: Array(dataset["dcat:keyword"]),
      available_formats: available_formats,
      spatial_coverage: dataset["dct:spatial"]&.dig("rdfs:label"),
      download_count: distributions.length
    }
  end

  # Generate a consistent ID for datasets
  def generate_dataset_id(dataset)
    # Use the @id if available, otherwise create from title
    dataset["@id"] || dataset["dct:title"]&.downcase&.gsub(/[^a-z0-9]+/, '_')
  end

  # Extract title from dataset ID for reverse lookup
  def extract_title_from_id(dataset_id)
    # If it's a URL-like ID, try to extract meaningful terms
    if dataset_id.include?('/')
      dataset_id.split('/').last
    else
      # Convert underscores to spaces for search
      dataset_id.gsub('_', ' ')
    end
  end

  # Find dataset by ID in the list
  def find_dataset_by_id(datasets, dataset_id)
    datasets.find { |dataset| generate_dataset_id(dataset) == dataset_id }
  end

  # Select the best distribution based on format preference
  def select_best_distribution(distributions, preferred_format)
    if preferred_format
      # Look for exact format match first
      exact_match = distributions.find do |dist|
        get_format_from_distribution(dist)&.downcase == preferred_format.downcase
      end
      return exact_match if exact_match
    end

    # Fall back to priority order
    FORMAT_PRIORITY.each do |format|
      match = distributions.find do |dist|
        get_format_from_distribution(dist)&.downcase == format.downcase
      end
      return match if match
    end

    # If no priority format found, return first available
    distributions.first
  end

  # Extract format from distribution
  def get_format_from_distribution(distribution)
    # Try multiple fields to determine format
    format = distribution["dct:format"]

    # If format is an object with rdfs:label, extract it
    if format.is_a?(Hash) && format["rdfs:label"]
      return format["rdfs:label"]
    end

    # If it's a string, use directly
    return format if format.is_a?(String)

    # Try to infer from download URL
    download_url = distribution["dcat:downloadURL"]
    if download_url
      case download_url.downcase
      when /\.csv/
        return "CSV"
      when /\.json/
        return "JSON"
      when /\.geojson/
        return "GeoJSON"
      when /\.shp/, /shapefile/
        return "Shapefile"
      when /\.xlsx?/
        return "Excel"
      when /\.kml/
        return "KML"
      end
    end

    # Try media type
    media_type = distribution["dcat:mediaType"]
    case media_type
    when /csv/
      "CSV"
    when /json/
      "JSON"
    when /shapefile/, /shp/
      "Shapefile"
    when /excel/, /xlsx/
      "Excel"
    when /kml/
      "KML"
    else
      "Unknown"
    end
  end

  # Truncate description for summary
  def truncate_description(description, max_length = 200)
    return nil unless description

    if description.length <= max_length
      description
    else
      "#{description[0, max_length]}..."
    end
  end
end

# Main execution
if __FILE__ == $0
  server_instance = DenverGeospatialServer.new
  server = server_instance.create_server

  # Start the MCP server with stdio transport
  server.run_stdio
end
