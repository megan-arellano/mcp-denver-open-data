#!/usr/bin/env ruby
# frozen_string_literal: true

require 'faraday'
require 'json'

puts "Simple API test for Denver Geospatial endpoint..."

begin
  # Create a basic Faraday connection with proper headers and timeout
  connection = Faraday.new do |faraday|
    faraday.request :url_encoded
    faraday.response :json
    faraday.adapter Faraday.default_adapter
    faraday.options.timeout = 30
    faraday.options.open_timeout = 10
    faraday.headers['Accept'] = 'application/json'
    faraday.headers['User-Agent'] = 'MCP-Denver-Geospatial-Client/1.0'
  end

  url = 'https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1'
  params = { q: 'parks' }

  puts "Making request to: #{url}"
  puts "Parameters: #{params}"
  puts "Headers: #{connection.headers}"

  response = connection.get(url, params)

  puts "\nResponse status: #{response.status}"
  puts "Response headers: #{response.headers}"
  puts "Response body length: #{response.body.to_s.length} characters"

  if response.success?
    puts "✓ API request successful!"

    if response.body.is_a?(Hash)
      puts "Response is JSON hash with keys: #{response.body.keys}"
    elsif response.body.is_a?(String)
      puts "Response is string, trying to parse as JSON..."
      parsed = JSON.parse(response.body)
      puts "Parsed JSON with keys: #{parsed.keys}"
    else
      puts "Response type: #{response.body.class}"
    end
  else
    puts "✗ API request failed with status: #{response.status}"
  end

rescue Faraday::TimeoutError => e
  puts "✗ Request timed out: #{e.message}"
rescue Faraday::Error => e
  puts "✗ Network error: #{e.message}"
rescue JSON::ParserError => e
  puts "✗ JSON parsing error: #{e.message}"
rescue => e
  puts "✗ Unexpected error: #{e.message}"
  puts e.backtrace.first(3)
end
