#!/usr/bin/env ruby

$LOAD_PATH.unshift(File.expand_path('lib', __dir__))

require 'denver_geospatial_client'
require 'mcp'
require 'mcp/server/transports/stdio_transport'

STDERR.puts "Starting debug server..."

begin
  STDERR.puts "Creating client..."
  client = DenverGeospatial::Client.new
  STDERR.puts "Client created successfully"

  server = MCP::Server.new(
    name: "denver_geospatial_debug",
    version: "1.0.0",
    tools: [],
    prompts: [],
    resources: []
  )

  STDERR.puts "Server created"

  server.define_tool(
    name: "search_datasets",
    description: "Debug search",
    input_schema: {
      type: "object",
      properties: {
        query: {
          type: "string",
          description: "Search query"
        }
      },
      required: ["query"]
    }
  ) do |query:|
    STDERR.puts "Tool called with query: #{query}"
    
    begin
      STDERR.puts "Calling client.search_datasets..."
      results = client.search_datasets(query: query, limit: 2)
      STDERR.puts "Got results: #{results.length} items"
      
      MCP::Tool::Response.new([
        {
          type: "text", 
          text: "Found #{results.length} datasets"
        }
      ])
    rescue => e
      STDERR.puts "Error in tool: #{e.class}: #{e.message}"
      STDERR.puts e.backtrace.join("\n")
      
      MCP::Tool::Response.new([
        {
          type: "text",
          text: "Error: #{e.message}"
        }
      ])
    end
  end

  STDERR.puts "Tool registered, starting transport..."
  transport = MCP::Server::Transports::StdioTransport.new(server)
  transport.open

rescue => e
  STDERR.puts "Error starting server: #{e.class}: #{e.message}"
  STDERR.puts e.backtrace.join("\n")
  exit 1
end
