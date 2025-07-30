#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'open3'
require 'timeout'

puts "Testing Denver Geospatial MCP Server Tools..."

server_cmd = "ruby bin/denver_geospatial_server.rb"
stdin, stdout, stderr, wait_thr = Open3.popen3(server_cmd)

def send_request(stdin, stdout, request)
  puts "\nSending: #{request[:method]}"
  stdin.puts(request.to_json)
  stdin.flush

  begin
    Timeout.timeout(10) do
      response = stdout.readline
      parsed = JSON.parse(response)
      puts "Response: #{parsed}"
      return parsed
    end
  rescue Timeout::Error
    puts "Timeout waiting for response"
    return nil
  rescue JSON::ParserError => e
    puts "JSON parse error: #{e.message}"
    return nil
  end
end

begin
  # 1. Initialize
  init_response = send_request(stdin, stdout, {
    jsonrpc: "2.0",
    id: 1,
    method: "initialize",
    params: {
      protocolVersion: "2024-11-05",
      capabilities: {},
      clientInfo: { name: "test-client", version: "1.0.0" }
    }
  })

  # 2. List tools
  tools_response = send_request(stdin, stdout, {
    jsonrpc: "2.0",
    id: 2,
    method: "tools/list"
  })

  # 3. Test search_datasets tool
  search_response = send_request(stdin, stdout, {
    jsonrpc: "2.0",
    id: 3,
    method: "tools/call",
    params: {
      name: "search_datasets",
      arguments: {
        query: "parks",
        limit: 2
      }
    }
  })

rescue => e
  puts "Error: #{e.message}"
  puts e.backtrace.first(3)

  # Check for stderr output
  unless stderr.eof?
    puts "\nServer stderr:"
    puts stderr.read
  end
ensure
  stdin.close
  stdout.close
  stderr.close
  Process.kill("TERM", wait_thr.pid) rescue nil
  wait_thr.join
end
