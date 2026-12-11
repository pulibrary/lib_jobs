# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WebDatabaseList::LibguidesAssetsFeed do
  describe '#fetch' do
    it 'returns json of the database list' do
      stub_libguides_az_list
      access_token = instance_double(Shared::AccessToken, fetch: 'MY_GREAT_ACCESS_TOKEN')
      feed = described_class.new(access_token:)

      expected = [{ 'id' => '56948275',
                    'name' => 'University of Manchester Library, Nashriyah: Digital Iranian History, Digitized Iranian newspapers and periodicals held by the University of Manchester',
                    'description' =>
         'The newspapers and periodicals digitized here many of which have been only partially accessible inside Iran, cover the defining moments from the following three eras...',
                    'url' => 'https://library.princeton.edu/resource/43952',
                    'site_id' => '77',
                    'type_id' => '10',
                    'owner_id' => '326138',
                    'az_vendor_id' => '0',
                    'meta' => { 'target' => '0', 'tn_url' => '', 'tn_height' => '', 'tn_width' => '', 'tn_alt_text' => '', 'more_info' => '', 'desc_pos' => '1', 'enable_proxy' => '1' },
                    'created' => '2020-08-28 14:24:17',
                    'updated' => '2023-01-20 02:54:01',
                    'slug_id' => '2745650',
                    'enable_hidden' => '0',
                    'az_vendor_name' => nil,
                    'subjects' =>
         [{ 'id' => '213486',
            'site_id' => '77',
            'parent_id' => '0',
            'name' => 'Near Eastern Studies',
            'ordering' => '0',
            'slug_id' => '0',
            'subject_id' => '213486',
            'content_id' => '56948275',
            'featured' => '0',
            'content_id_count' => '1' }],
                    'friendly_url' => 'https://libguides.princeton.edu/resource/43952',
                    'internal_note' => '',
                    'library_review' => '',
                    'alt_names' => '' }]
      expect(feed.fetch).to eq(expected)
      expect(access_token).to have_received(:fetch)
    end

    context 'when Libguides does not return a list of databases' do
      let(:access_token) { instance_double(Shared::AccessToken, fetch: 'MY_GREAT_ACCESS_TOKEN') }
      let(:feed) { described_class.new(access_token:) }

      it 'raises a FetchError for an error status' do
        stub_libguides_az_list(status: 500, body: 'Internal Server Error')
        expect { feed.fetch }.to raise_error(described_class::FetchError, /HTTP 500: Internal Server Error/)
      end

      it 'raises a FetchError for a JSON object instead of an array' do
        stub_libguides_az_list(body: '{"error":"invalid_token"}')
        expect { feed.fetch }.to raise_error(described_class::FetchError, /returned a Hash instead of a list of databases/)
      end

      it 'raises a FetchError for invalid JSON' do
        stub_libguides_az_list(body: '<html>Service Unavailable</html>')
        expect { feed.fetch }.to raise_error(described_class::FetchError, /invalid JSON/)
      end
    end
  end
end
