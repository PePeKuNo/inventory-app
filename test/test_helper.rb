ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

# Stands in for Net::HTTP in service tests: records requests, answers with queued responses.
class FakeHttp
  attr_reader :requests

  def initialize(*responses)
    @responses = responses
    @requests = []
  end

  def self.response(code, body)
    klass = Net::HTTPResponse::CODE_TO_OBJ.fetch(code.to_s)
    klass.new("1.1", code.to_s, "").tap do |response|
      response.instance_variable_set(:@body, body.is_a?(String) ? body : body.to_json)
      response.instance_variable_set(:@read, true)
    end
  end

  def post_form(uri, params)
    @requests << { uri: uri.to_s, params: }
    @responses.shift
  end

  def post(uri, body, headers = {})
    @requests << { uri: uri.to_s, body:, headers: }
    @responses.shift
  end
end
