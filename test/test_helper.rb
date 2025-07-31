# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'minitest/autorun'
require 'webmock/minitest'


# Disable external HTTP requests during tests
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
