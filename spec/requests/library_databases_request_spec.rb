# frozen_string_literal: true
require 'rails_helper'

RSpec.describe 'Library Events csv', type: :request do
  ['/library-databases', '/library-databases.csv'].each do |path|
    describe "GET #{path}" do
      it 'returns a csv' do
        stub_libapps_token
        stub_libguides_az_list

        get path

        expect(response).to be_successful
        expect(response.media_type).to eq 'text/csv'
        expect(response.body).to include 'Digitized Iranian newspapers and periodicals held by the University of Manchester'
        expect { CSV.parse(response.body) }.not_to raise_error
      end

      it 'returns a 503 when Libguides is unavailable and there is no earlier list' do
        stub_libapps_token
        stub_libguides_az_list(status: 503, body: 'Service Unavailable')
        allow(Honeybadger).to receive(:notify)

        get path

        expect(response).to have_http_status(:service_unavailable)
        expect(response.headers['Retry-After']).to eq '300'
        expect(Honeybadger).to have_received(:notify)
      end
    end
  end
end
