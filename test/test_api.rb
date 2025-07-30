#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative '../lib/denver_geospatial_client'

puts "Testing API Client directly..."

begin
  client = DenverGeospatial::Client.new
  puts "✓ Client created successfully"

  puts "\nTesting search_datasets method..."
  results = client.search_datasets(query: "parks", limit: 2)

  puts "✓ API call successful!"
  puts "Results type: #{results.class}"
  puts "Results count: #{results.length}"

  if results.any?
    puts "\nFirst result keys: #{results.first.keys}"
    puts "Title: #{results.first[:title]}"
  end

rescue => e
  puts "✗ Error: #{e.message}"
  puts e.backtrace.first(5)
end
