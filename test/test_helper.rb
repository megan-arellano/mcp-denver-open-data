# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'minitest/autorun'
require 'webmock/minitest'
require 'vcr'

# Configure VCR
VCR.configure do |config|
  config.cassette_library_dir = "test/vcr_cassettes"
  config.hook_into :webmock
  config.default_cassette_options = {
    record: :once,
    match_requests_on: [:method, :uri, :headers, :body]
  }

  # Filter sensitive data if needed
  config.filter_sensitive_data('<API_KEY>') { ENV['API_KEY'] }
  config.filter_sensitive_data('<USER_AGENT>') do |interaction|
    interaction.request.headers['User-Agent']&.first
  end
end

# Disable external HTTP requests during tests (VCR will handle allowed ones)
WebMock.disable_net_connect!(allow_localhost: true)

# Common test utilities
class Minitest::Test
  def setup
    WebMock.reset!
  end

  def teardown
    WebMock.reset!
  end
end
