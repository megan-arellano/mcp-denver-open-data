#!/bin/bash
# Installation script for Denver Geospatial Data MCP Server

set -e

echo "🏔️  Denver Geospatial Data MCP Server Installer"
echo "================================================"

# Check if Ruby is installed
if ! command -v ruby &> /dev/null; then
    echo "❌ Ruby is not installed. Please install Ruby 2.7 or higher."
    echo "   Visit: https://www.ruby-lang.org/en/downloads/"
    exit 1
fi

# Check Ruby version
ruby_version=$(ruby -v | cut -d' ' -f2 | cut -d'.' -f1,2)
required_version="2.7"

if ! ruby -e "exit(RUBY_VERSION >= '$required_version' ? 0 : 1)" 2>/dev/null; then
    echo "❌ Ruby version $ruby_version is too old. Please install Ruby $required_version or higher."
    exit 1
fi

echo "✅ Ruby version: $(ruby -v | cut -d' ' -f2)"

# Check if Bundler is installed
if ! command -v bundle &> /dev/null; then
    echo "📦 Installing Bundler..."
    gem install bundler
fi

# Install dependencies
echo "📦 Installing dependencies..."
bundle install

# Make server executable
echo "🔧 Making server executable..."
chmod +x bin/denver_geospatial_server.rb

# Run tests
echo "🧪 Running tests..."
ruby test/denver_geospatial_client_test.rb
ruby test/utils_test.rb

# Get the current directory
current_dir=$(pwd)

echo ""
echo "✅ Installation complete!"
echo ""
echo "📋 Next steps:"
echo "1. Add this server to your IDE's MCP configuration:"
echo ""
echo "   {\"servers\": {"
echo "     \"denver-open-data\": {"
echo "       \"command\": \"$current_dir/bin/denver_geospatial_server.rb\","
echo "       \"type\": \"stdio\""
echo "     }"
echo "   }}"
echo ""
echo "2. For VS Code with GitHub Copilot, add to:"
echo "   ~/Library/Application Support/Code/User/mcp.json (macOS)"
echo "   %APPDATA%/Code/User/mcp.json (Windows)"
echo "   ~/.config/Code/User/mcp.json (Linux)"
echo ""
echo "3. Restart your IDE to load the new MCP server"
echo ""
echo "🚀 You can now search Denver's geospatial data from your IDE!"
echo "   Try: 'Find datasets about parks in Denver'"
