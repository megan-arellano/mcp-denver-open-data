#!/usr/bin/env ruby
# frozen_string_literal: true

puts "Testing MCP Components..."

puts "\n1. Testing MCP SDK imports..."
begin
  require 'mcp'
  puts "✓ MCP SDK import successful!"
rescue => e
  puts "✗ MCP SDK import failed: #{e.message}"
  puts e.backtrace.first(3)
end

puts "\n2. Testing client require..."
begin
  require_relative 'lib/denver_geospatial_client'
  puts "✓ Client require successful!"
rescue => e
  puts "✗ Client require failed: #{e.message}"
  puts e.backtrace.first(3)
end

puts "\nDebugging complete!"
