#!/usr/bin/env ruby
# frozen_string_literal: true

# Add the lib directory to the load path
lib_path = File.expand_path('../lib', __dir__)
$LOAD_PATH.unshift(lib_path) unless $LOAD_PATH.include?(lib_path)

require 'mcp'
require 'mcp/server/transports/stdio_transport'
require 'denver_geospatial_client'

# Create Denver Geospatial MCP Server
class DenverGeospatialServer
  def initialize
    @client = DenverGeospatial::Client.new
    @server = create_server
  end

  def start
    transport = MCP::Server::Transports::StdioTransport.new(@server)
    transport.open
  end

  private

  def create_server
    server_instance = self

    server = MCP::Server.new(
      name: "denver_geospatial",
      version: "1.0.0",
      tools: [],
      prompts: [],
      resources: []
    )

    # Define search_datasets tool
    server.define_tool(
      name: "search_datasets",
      description: "Search Denver's geospatial open data catalog for datasets. Returns a summary list of matching datasets with their available formats and metadata.",
      input_schema: {
        type: "object",
        properties: {
          query: {
            type: "string",
            description: "Search query (e.g., 'grocery store', 'parks', 'crime data')"
          },
          format: {
            type: "string",
            description: "Filter by data format (e.g., 'CSV', 'GeoJSON', 'Shapefile')",
            enum: ["CSV", "GeoJSON", "JSON", "Shapefile", "SHP", "Excel", "XLSX", "KML", "PDF"]
          },
          updated_within_days: {
            type: "integer",
            description: "Only show datasets updated within the last N days",
            minimum: 1,
            maximum: 3650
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
    ) do |query:, format: nil, updated_within_days: nil, limit: 20|
      server_instance.handle_search_datasets(query, format, updated_within_days, limit)
    end

    # Define download_dataset tool
    server.define_tool(
      name: "download_dataset",
      description: "Get download information for a specific dataset. Returns the download URL and metadata for the dataset in the requested format.",
      input_schema: {
        type: "object",
        properties: {
          dataset_id: {
            type: "string",
            description: "The dataset ID or title (from search results)"
          },
          format: {
            type: "string",
            description: "Preferred download format (e.g., 'CSV', 'GeoJSON', 'Shapefile'). If not specified, defaults to CSV or best available format.",
            enum: ["CSV", "GeoJSON", "JSON", "Shapefile", "SHP", "Excel", "XLSX", "KML", "PDF"]
          }
        },
        required: ["dataset_id"]
      }
    ) do |dataset_id:, format: nil|
      server_instance.handle_download_dataset(dataset_id, format)
    end

    server
  end

  public

  # Public methods for tool handlers

  def handle_search_datasets(query, format, updated_within_days, limit)
    begin
      results = @client.search_datasets(
        query: query,
        format: format,
        updated_within_days: updated_within_days,
        limit: limit
      )

      if results.empty?
        return MCP::Tool::Response.new([
          {
            type: "text",
            text: "No datasets found matching query: '#{query}'" +
                  (format ? " with format: #{format}" : "") +
                  (updated_within_days ? " updated within #{updated_within_days} days" : "")
          }
        ])
      end

      # Format results for display
      text_content = format_search_results_text(results, query, format, updated_within_days)

      MCP::Tool::Response.new([
        {
          type: "text",
          text: text_content
        }
      ])

    rescue => e
      MCP::Tool::Response.new([
        {
          type: "text",
          text: "Error searching datasets: #{e.message}"
        }
      ])
    end
  end

  def handle_download_dataset(dataset_id, format)
    begin
      result = @client.download_dataset(dataset_id, format: format)

      if result[:error]
        return MCP::Tool::Response.new([
          {
            type: "text",
            text: "Error: #{result[:error]}"
          }
        ])
      end

      text_content = format_download_result_text(result)

      MCP::Tool::Response.new([
        {
          type: "text",
          text: text_content
        }
      ])

    rescue => e
      MCP::Tool::Response.new([
        {
          type: "text",
          text: "Error downloading dataset: #{e.message}"
        }
      ])
    end
  end

  def format_search_results_text(results, query, format, updated_within_days)
    header = "## Denver Geospatial Data Search Results\n\n"
    header += "**Query:** #{query}\n"
    header += "**Format Filter:** #{format}\n" if format
    header += "**Updated Within:** #{updated_within_days} days\n" if updated_within_days
    header += "**Results:** #{results.size} datasets found\n\n"

    results_text = results.map.with_index(1) do |dataset, index|
      formats_list = dataset[:available_formats].join(", ")
      themes_list = dataset[:themes].empty? ? "None" : dataset[:themes].join(", ")
      keywords_list = dataset[:keywords].empty? ? "None" : dataset[:keywords].first(3).join(", ")

      "### #{index}. #{dataset[:title]}\n" +
      "**ID:** `#{dataset[:id]}`\n" +
      "**Description:** #{dataset[:description]}\n" +
      "**Publisher:** #{dataset[:publisher]}\n" +
      "**Last Modified:** #{dataset[:modified] || 'Unknown'}\n" +
      "**Available Formats:** #{formats_list}\n" +
      "**Themes:** #{themes_list}\n" +
      "**Keywords:** #{keywords_list}\n" +
      "**Download Options:** #{dataset[:download_count]} format(s) available\n"
    end.join("\n")

    footer = "\n---\n**Next Steps:**\n" +
             "• Use `download_dataset` with a dataset ID to get download links\n" +
             "• Specify a format preference when downloading (e.g., 'CSV', 'GeoJSON')\n" +
             "• Dataset IDs can be copied from the results above"

    header + results_text + footer
  end

  def format_download_result_text(result)
    header = "## Dataset Download Information\n\n"

    content = "**Dataset:** #{result[:title]}\n" +
              "**ID:** `#{result[:dataset_id]}`\n" +
              "**Format:** #{result[:format]}\n" +
              "**Download URL:** #{result[:download_url]}\n"

    content += "**File Size:** #{format_file_size(result[:file_size])}\n" if result[:file_size]
    content += "**Description:** #{result[:description]}\n" if result[:description] && !result[:description].empty?

    footer = "\n---\n**Download Instructions:**\n" +
             "• Copy the download URL above\n" +
             "• Use wget, curl, or your browser to download the file\n" +
             "• The file will be in #{result[:format]} format"

    header + content + footer
  end

  def format_file_size(size_bytes)
    return "Unknown" unless size_bytes

    size = size_bytes.to_i
    return "#{size} bytes" if size < 1024

    size = size / 1024.0
    return "#{size.round(1)} KB" if size < 1024

    size = size / 1024.0
    return "#{size.round(1)} MB" if size < 1024

    size = size / 1024.0
    "#{size.round(1)} GB"
  end
end

# Start the server if this file is run directly
if __FILE__ == $PROGRAM_NAME
  begin
    puts "Starting Denver Geospatial MCP Server..." if $DEBUG
    server = DenverGeospatialServer.new
    server.start
  rescue Interrupt
    puts "\nServer interrupted. Exiting..." if $DEBUG
    exit(0)
  rescue => e
    puts "Fatal error: #{e.message}" if $DEBUG
    puts e.backtrace.join("\n") if $DEBUG
    exit(1)
  end
end
