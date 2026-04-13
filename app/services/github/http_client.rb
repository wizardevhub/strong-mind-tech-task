require "json"
require "net/http"

module Github
  class HttpClient
    BASE_HEADERS = {
      "Accept" => "application/vnd.github+json",
      "User-Agent" => "strongmind-github-ingestor"
    }.freeze

    # Performs GET and parses JSON when possible. Never raises on invalid JSON;
    # returns [response, nil] instead so callers can handle rate limits and errors.
    def get(url)
      uri = URI.parse(url)
      request = Net::HTTP::Get.new(uri)
      BASE_HEADERS.each { |key, value| request[key] = value }

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
        http.request(request)
      end

      [response, parse_json_body(response.body)]
    end

    private

    def parse_json_body(body)
      return nil if body.nil?

      str = body.to_s.strip
      return nil if str.empty?

      JSON.parse(str)
    rescue JSON::ParserError
      nil
    end
  end
end
