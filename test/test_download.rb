#!/usr/bin/env ruby

require 'json'
require 'open3'

puts "Testing download_dataset tool..."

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
        name: "test",
        version: "1.0.0"
      }
    }
  }

  stdin.puts(init_request.to_json)
  stdin.flush
  response = JSON.parse(stdout.gets)
  puts "Initialize successful"

  # Test download_dataset tool
  download_request = {
    jsonrpc: "2.0",
    id: 2,
    method: "tools/call",
    params: {
      name: "download_dataset",
      arguments: {
        dataset_id: "https://opendata-geospatialdenver.hub.arcgis.com/datasets/geospatialDenver::trails-and-sidewalks",
        format: "CSV"
      }
    }
  }

  puts "Testing download_dataset with trails-and-sidewalks dataset..."
  stdin.puts(download_request.to_json)
  stdin.flush
  
  response = JSON.parse(stdout.gets)
  puts "Download response received:"
  
  if response["result"] && response["result"]["content"]
    content = response["result"]["content"][0]["text"]
    puts content
  else
    puts "Error: #{response}"
  end

ensure
  stdin.close
  stdout.close
  stderr.close
  Process.kill("TERM", wait_thr.pid) rescue nil
  wait_thr.join
end
