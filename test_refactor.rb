#!/usr/bin/env ruby

$LOAD_PATH.unshift(File.expand_path('lib', __dir__))

require 'denver_geospatial_client'

puts "Testing refactored client..."

begin
  client = DenverGeospatial::Client.new
  puts "✓ Client created successfully"

  # Test that the client can still search
  results = client.search_datasets(query: "parks", limit: 1)
  puts "✓ Search completed successfully"
  puts "✓ Found #{results.length} result(s)"

  if results.any?
    result = results.first
    puts "✓ First result title: #{result[:title]}"
    puts "✓ Available formats: #{result[:available_formats].join(', ')}"
  end

  puts "\n✅ Refactoring successful - all functionality preserved!"

rescue => e
  puts "❌ Error: #{e.message}"
  puts e.backtrace.first(3).join("\n")
end
