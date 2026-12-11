# frozen_string_literal: true
require 'rails_helper'

RSpec.describe 'Open Marc Records', type: :request do
  it 'displays a record for download' do
    get '/open-marc-records'
    expect(response.body).to include('test.tar.gz')
  end
  it 'displays when the dataset was last updated' do
    get '/open-marc-records'
    expect(response.body).to include('Last updated <time datetime="2026-11-27">November 27, 2026</time>')
  end
  it 'downloads a file' do
    get '/open-marc-records/download/0'
    expect(response.headers['Content-Type']).to eq 'application/x-gzip'
    expect(response.headers['Content-Disposition']).to eq "attachment; filename=\"test.tar.gz\"; filename*=UTF-8''test.tar.gz"
  end

  it 'returns a 404 for nonexistant file' do
    get '/open-marc-records/download/5'
    expect(response.code).to eq '404'
  end
end
