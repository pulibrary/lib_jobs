# frozen_string_literal: true
require 'rails_helper'

RSpec.describe AlmaOpenData::RefreshJob, type: :model do
  let(:destination) { Pathname.new(Dir.mktmpdir) }
  let(:list) { instance_double(AlmaPodRecords::AlmaPodFileList) }
  let(:remote_files) { ['open_data_1.tar.gz', 'open_data_2.tar.gz'] }
  let(:job) { described_class.new(file_list: list, destination:) }

  before do
    allow(list).to receive(:files).and_return remote_files
    allow(list).to receive(:download_and_decompress_file) { [StringIO.new('<collection/>')] }
    destination.join('old_dump.tar.gz').write('old')
  end

  after { FileUtils.rm_rf(destination) }

  describe '#run' do
    it 'replaces the published files with the cleaned new dump' do
      travel_to Time.zone.parse('2026-12-11T12:30:00Z') do
        job.run
      end
      expect(Dir.children(destination).sort).to eq [
        '.last_updated',
        'princeton_open_data.2026-12-11.part_001.xml.gz',
        'princeton_open_data.2026-12-11.part_002.xml.gz'
      ]
      contents = Zlib::GzipReader.open(destination.join('princeton_open_data.2026-12-11.part_001.xml.gz'), &:read)
      expect(contents).to include('<collection xmlns="http://www.loc.gov/MARC21/slim">')
      expect(job.last_updated).to eq Time.zone.parse('2026-12-11T12:30:00Z')
      expect(DataSet.last.data).to include('open_data_1.tar.gz, open_data_2.tar.gz')
    end

    context 'when Alma has not published anything new' do
      let(:remote_files) { [] }

      it 'leaves the published files alone' do
        job.run
        expect(Dir.children(destination)).to eq ['old_dump.tar.gz']
        expect(DataSet.last.data).to eq 'No new Open Data dump found on the SFTP server'
      end
    end

    context 'when a download fails' do
      before { allow(list).to receive(:download_and_decompress_file).and_raise(Net::SFTP::StatusException.new(Net::SFTP::Response.new(nil, code: 2))) }

      it 'keeps the files that were already published' do
        expect { job.run }.to raise_error(Net::SFTP::StatusException)
        expect(Dir.children(destination)).to include('old_dump.tar.gz')
      end
    end
  end

  describe 'choosing which SFTP files to fetch' do
    before { allow(AlmaPodRecords::AlmaPodFileList).to receive(:new).and_return(list) }

    it 'looks for files newer than the last refresh' do
      destination.join('.last_updated').write('2026-11-27T12:30:00Z')
      described_class.new(destination:)
      expect(AlmaPodRecords::AlmaPodFileList).to have_received(:new).with(
        input_sftp_base_dir: '/alma/open_data',
        file_pattern: '\.tar\.gz$',
        since: Time.zone.parse('2026-11-27T12:30:00Z')
      )
    end

    it 'looks back one publishing cycle on the first run' do
      travel_to Time.zone.parse('2026-12-11T12:30:00Z') do
        described_class.new(destination:)
      end
      expect(AlmaPodRecords::AlmaPodFileList).to have_received(:new).with(hash_including(since: Time.zone.parse('2026-11-25T12:30:00Z')))
    end
  end
end
