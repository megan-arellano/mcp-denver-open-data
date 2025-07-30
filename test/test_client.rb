#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'open3'
require 'timeout'

puts "Testing MCP Server with proper JSON-RPC messages..."

# Start the server process
server_cmd = "ruby bin/denver_geospatial_server.rb"
stdin, stdout, stderr, wait_thr = Open3.popen3(server_cmd)

begin
  # Send initialize request
  init_request = {
    jsonrpc: "2.0",
    id: 1,
    method: "initialize",
    params: {
      protocolVersion: "2024-11-05",
      capabilities: {},
      clientInfo: {
        name: "test-client",
        version: "1.0.0"
      }
    }
  }

  puts "Sending initialize request..."
  stdin.puts(init_request.to_json)
  stdin.flush

  # Read response with timeout
  response = nil
  begin
    Timeout.timeout(5) do
      response = stdout.readline
    end
    puts "Response: #{response}"

    # Parse the response
    parsed = JSON.parse(response)
    puts "Parsed response: #{parsed}"

  rescue Timeout::Error
    puts "No response received within 5 seconds"
  rescue JSON::ParserError => e
    puts "JSON parse error: #{e.message}"
    puts "Raw response: #{response}"
  end

rescue => e
  puts "Error: #{e.message}"
  puts e.backtrace.first(3)
ensure
  # Clean up
  stdin.close
  stdout.close
  stderr.close
  Process.kill("TERM", wait_thr.pid) rescue nil
  wait_thr.join
end
