# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WebDatabaseList::DatabasesFeed do
  describe('CSV file generation') do
    let(:report_filename) { Pathname.new(Hanami.app.root.join('tmp/databases.csv')) }
    let(:first_row) do
      ['2938715',
       'Africa Knowledge Project',
       'Provides access to these journals: JENDa : a journal of culture and African women studies; West Africa review; ProudFlesh : new Afrikan journal of culture, ' \
       'politics and consciousness; Ijele : art ejournal of the African world ; African journal of criminology and justice studies and Journal of African philosophy; ' \
       'and the following databases: Kiswahili story database; African music database and the Biafran War database : Africa\'s first modern genocide (1967-1970)',
       nil,
       'http://www.africaknowledgeproject.org',
       'https://libguides.princeton.edu/resource/5014',
       'African Studies']
    end
    let(:feed) do
      described_class.new(libguides_assets_feed:, report_filename: -> { report_filename })
    end
    let(:libguides_assets_feed) do
      instance_double(WebDatabaseList::LibguidesAssetsFeed, fetch: JSON.parse(File.read(file_fixture('libguides_databases.json'))))
    end

    around do |example|
      FileUtils.rm_f(report_filename)
      example.run
      FileUtils.rm_f(report_filename)
    end

    it 'creates a CSV file' do
      feed.run
      expect(File.exist?(report_filename)).to be true
    end

    it 'the CSV file has a header row and one row for each database' do
      feed.run
      expect(CSV.read(report_filename).length).to eq(5)
    end

    it 'the first row of data is correct' do
      feed.run
      expect(CSV.read(report_filename).second).to eq(first_row)
    end

    it 'skips rows that do not have a friendly_url' do
      feed.run
      records = CSV.read(report_filename)
      expect(records.select { |record| record.include?('African American Song') }).to be_empty
    end

    it 'logs skipped rows' do
      allow(Rails.logger).to receive(:warn)
      feed.run
      expect(Rails.logger).to have_received(:warn).once.with('Skipping database without friendly_url. Database id: 2938725, Database name: African American Song')
    end

    context 'when run at a particular time' do
      let(:run_time) { Time.zone.local(2022, 3, 14, 15, 9, 26) }

      before do
        allow(Time).to receive(:now).and_return(run_time)
      end

      it 'records that time in the database' do
        feed.run
        expect(DataSet.order(:created_at).last.report_time).to eq(run_time)
      end
    end

    context 'when the process has already been run in the past 2 hours' do
      let(:original_data_set) do
        FactoryBot.create(:data_set,
                          category: 'DatabasesFeed',
                          data_file: 'library_databases_20221109.csv')
      end

      before do
        original_data_set.save
        allow(File).to receive_messages(exist?: true, mtime: 1.minute.ago)
      end

      it 'returns the existing dataset' do
        expect { feed.run }.not_to(change(DataSet, :count))
      end
    end

    context 'when Libguides does not return a list of databases' do
      let(:libguides_assets_feed) { instance_double(WebDatabaseList::LibguidesAssetsFeed) }
      let(:error) { WebDatabaseList::LibguidesAssetsFeed::FetchError.new('Libguides A-Z API returned a Hash instead of a list of databases') }

      before do
        allow(libguides_assets_feed).to receive(:fetch).and_raise(error)
        allow(Honeybadger).to receive(:notify)
      end

      it 'reports the error to Honeybadger' do
        expect { feed.run }.to raise_error(error)
        expect(Honeybadger).to have_received(:notify).with(error)
      end

      it 'does not write a CSV file' do
        expect { feed.run }.to raise_error(error)
        expect(File.exist?(report_filename)).to be false
      end

      context 'when there is an earlier report' do
        let(:earlier_report) { Pathname.new(Hanami.app.root.join('tmp/earlier_databases.csv')) }

        before do
          File.write(earlier_report, "id,name\n1,An earlier database\n")
          File.utime(3.hours.ago.to_time, 3.hours.ago.to_time, earlier_report)
          FactoryBot.create(:data_set, category: 'DatabasesFeed', data_file: earlier_report.to_s)
        end

        after { FileUtils.rm_f(earlier_report) }

        it 'keeps serving the earlier report' do
          expect { feed.run }.not_to(change(DataSet, :count))
          expect(feed.read_most_recent_report).to include('An earlier database')
          expect(Honeybadger).to have_received(:notify).with(error)
        end
      end
    end
  end
end
