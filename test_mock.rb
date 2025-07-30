#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative 'lib/denver_geospatial_client'

puts "Testing with mock data fallback..."

module DenverGeospatial
  class Client
    # Override search_datasets for testing with mock data
    def search_datasets_with_fallback(query:, format: nil, updated_within_days: nil, limit: 20)
      begin
        # Try real API first with short timeout
        @connection.options.timeout = 5
        search_datasets(query: query, format: format, updated_within_days: updated_within_days, limit: limit)
      rescue => e
        puts "API failed (#{e.message}), using mock data..."
        mock_search_results(query, format, limit)
      end
    end

    private

    def mock_search_results(query, format, limit)
      mock_datasets = [
        {
          id: "denver_parks_boundaries",
          title: "Denver Parks and Open Space Boundaries",
          description: "Polygon boundaries of parks, open space, and recreation facilities in Denver",
          modified: "2024-07-15",
          publisher: "City and County of Denver",
          available_formats: ["Shapefile", "GeoJSON", "CSV"],
          download_count: 3,
          themes: ["environment", "recreation"],
          keywords: ["parks", "recreation", "boundaries"]
        },
        {
          id: "grocery_stores_denver",
          title: "Licensed Grocery Stores in Denver",
          description: "Point locations of licensed grocery stores and supermarkets",
          modified: "2024-07-20",
          publisher: "Denver Department of Public Health",
          available_formats: ["CSV", "GeoJSON"],
          download_count: 2,
          themes: ["health", "business"],
          keywords: ["grocery", "food", "business", "licenses"]
        }
      ]

      # Filter by query
      filtered = mock_datasets.select do |dataset|
        dataset[:title].downcase.include?(query.downcase) ||
        dataset[:keywords].any? { |k| k.downcase.include?(query.downcase) }
      end

      # Apply format filter if specified
      if format
        filtered = filtered.select do |dataset|
          dataset[:available_formats].any? { |f| f.downcase.include?(format.downcase) }
        end
      end

      filtered.first(limit)
    end
  end
end

# Test the fallback functionality
begin
  client = DenverGeospatial::Client.new
  results = client.search_datasets_with_fallback(query: "parks", limit: 2)

  puts "✓ Search successful!"
  puts "Found #{results.length} datasets:"

  results.each_with_index do |dataset, i|
    puts "\n#{i + 1}. #{dataset[:title]}"
    puts "   ID: #{dataset[:id]}"
    puts "   Formats: #{dataset[:available_formats].join(', ')}"
    puts "   Modified: #{dataset[:modified]}"
  end

rescue => e
  puts "✗ Error: #{e.message}"
  puts e.backtrace.first(3)
end
