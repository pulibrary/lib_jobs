# frozen_string_literal: true
module LibraryDatabases
  module Actions
    class Index < LibJobsHanami::Action
      def handle(_request, response)
        feed = WebDatabaseList::DatabasesFeed.new
        feed.run
        response.format = :csv
        response.body = feed.read_most_recent_report
      rescue WebDatabaseList::LibguidesAssetsFeed::FetchError
        # Already reported to Honeybadger by the feed; there is no earlier list to fall back on
        response.headers['Retry-After'] = '300'
        halt 503, 'The database list is temporarily unavailable'
      end
    end
  end
end
