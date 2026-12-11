# frozen_string_literal: true

module WebDatabaseList
  # This class represents the information we can obtain about databases from Libguides
  class LibguidesAssetsFeed
    include Deps['shared.access_token', 'settings']

    # Raised when Libguides does not give us a list of databases,
    # e.g. because of an expired token, a rate limit, or an outage
    class FetchError < StandardError; end

    def fetch
      uri = URI('https://lgapi-us.libapps.com/1.2/az?expand=subjects,friendly_url,az_props')
      req = Net::HTTP::Get.new(uri)
      req['Authorization'] = authorization_header

      response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) do |http|
        http.request(req)
      end
      parse(response)
    end

    private

    def parse(response)
      raise FetchError, "Libguides A-Z API returned HTTP #{response.code}: #{response.body.to_s.truncate(500)}" unless response.is_a?(Net::HTTPSuccess)

      databases = JSON.parse(response.body)
      raise FetchError, "Libguides A-Z API returned a #{databases.class} instead of a list of databases: #{response.body.truncate(500)}" unless databases.is_a?(Array)

      databases
    rescue JSON::ParserError => e
      raise FetchError, "Libguides A-Z API returned invalid JSON: #{e.message.truncate(500)}"
    end

    def authorization_header
      "Bearer #{access_token.fetch(client_id: settings.libguides_client_id,
                                   client_secret: settings.libguides_client_secret,
                                   token_host: 'lgapi-us.libapps.com',
                                   token_path: '/1.2/oauth/token')}"
    end
  end
end
