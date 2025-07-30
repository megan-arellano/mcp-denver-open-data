#!/usr/bin/env ruby
# frozen_string_literal: true

require 'faraday'
require 'json'

puts "Testing Denver API with different approaches..."

# Test 1: Basic connectivity
puts "\n1. Testing basic connectivity..."
begin
  conn = Faraday.new('https://opendata-geospatialdenver.hub.arcgis.com') do |f|
    f.options.timeout = 10
    f.options.open_timeout = 5
  end

  response = conn.get('/')
  puts "✓ Site is reachable (status: #{response.status})"
rescue => e
  puts "✗ Site not reachable: #{e.message}"
end

# Test 2: API endpoint without parameters
puts "\n2. Testing API endpoint (no params)..."
begin
  conn = Faraday.new do |f|
    f.options.timeout = 15
    f.options.open_timeout = 10
    f.headers['Accept'] = 'application/json'
  end

  response = conn.get('https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1')
  puts "✓ API endpoint responds (status: #{response.status})"
  puts "Content-Type: #{response.headers['content-type']}"
  puts "Response size: #{response.body.length} bytes"
rescue => e
  puts "✗ API endpoint failed: #{e.message}"
end

# Test 3: API endpoint with query parameter
puts "\n3. Testing API endpoint with query..."
begin
  conn = Faraday.new do |f|
    f.options.timeout = 20
    f.options.open_timeout = 10
    f.headers['Accept'] = 'application/json'
  end

  response = conn.get('https://opendata-geospatialdenver.hub.arcgis.com/api/feed/dcat-ap/2.0.1', { q: 'parks' })
  puts "✓ API with query responds (status: #{response.status})"
  puts "Content-Type: #{response.headers['content-type']}"
  puts "Response size: #{response.body.length} bytes"

  # Try to parse as JSON
  if response.headers['content-type']&.include?('json')
    data = JSON.parse(response.body)
    puts "✓ Valid JSON response"
    puts "Top-level keys: #{data.keys}" if data.is_a?(Hash)
  end
rescue Faraday::TimeoutError
  puts "✗ Request timed out"
rescue JSON::ParserError => e
  puts "✗ JSON parsing failed: #{e.message}"
rescue => e
  puts "✗ Request failed: #{e.message}"
end
