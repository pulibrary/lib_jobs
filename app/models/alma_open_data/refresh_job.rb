# frozen_string_literal: true
module AlmaOpenData
  # Picks up the full Open Data dump that Alma publishes from the POD
  # publishing profile, cleans the records the same way we clean them for
  # POD, and replaces the files offered at /open-marc-records.
  #
  # The job only acts when Alma has published something new since the last
  # refresh, so it is safe to schedule more often than Alma publishes.
  class RefreshJob < LibJob
    LAST_UPDATED_FILE = OpenMarcRecords::Repos::MarcFiles::LAST_UPDATED_FILE
    STAGING_DIR = '.staging'
    # Look back a little over one two-week publishing cycle on the first run
    FIRST_RUN_LOOKBACK = 16.days

    def initialize(file_list: nil, destination: nil, since: nil)
      @destination = Pathname.new(destination || OpenMarcRecords::Slice['settings'].open_marc_records_location)
      @file_list = file_list || AlmaPodRecords::AlmaPodFileList.new(
        input_sftp_base_dir: Rails.application.config.alma_sftp.open_data_output_path,
        file_pattern: Rails.application.config.alma_sftp.open_data_file_pattern,
        since: since || last_updated || FIRST_RUN_LOOKBACK.ago
      )
    end

    def category = 'AlmaOpenData'

    def handle(data_set:)
      remote_files = @file_list.files
      if remote_files.empty?
        data_set.data = 'No new Open Data dump found on the SFTP server'
        return data_set
      end

      published = publish(remote_files)
      data_set.data = "Published #{published.join(', ')} from #{remote_files.join(', ')}"
      data_set
    end

    # When the files currently on offer were published, or nil if never
    def last_updated
      marker = @destination.join(LAST_UPDATED_FILE)
      Time.zone.parse(marker.read.strip) if marker.exist?
    end

    private

    # Build the new set in a hidden staging folder on the same mount, so the
    # page never lists half-written files, then swap it in.
    def publish(remote_files)
      timestamp = Time.zone.now
      staging = @destination.join(STAGING_DIR)
      FileUtils.rm_rf(staging)
      FileUtils.mkdir_p(staging)

      part = 0
      remote_files.each do |remote_filename|
        @file_list.download_and_decompress_file(remote_filename).each do |contents|
          part += 1
          write_file(file_path: staging.join(file_name(timestamp:, part:)), contents:)
        end
      end

      swap_in(staging:, timestamp:)
    end

    def file_name(timestamp:, part:)
      "princeton_open_data.#{timestamp.strftime('%Y-%m-%d')}.part_#{format('%03d', part)}.xml.gz"
    end

    def write_file(file_path:, contents:)
      Zlib::GzipWriter.open(file_path) do |gz|
        MarcCollection.new(contents).write(gz)
      end
    end

    def swap_in(staging:, timestamp:)
      old_files = visible_files(@destination)
      new_files = visible_files(staging)
      new_files.each { |name| FileUtils.mv(staging.join(name), @destination.join(name)) }
      (old_files - new_files).each { |name| FileUtils.rm_f(@destination.join(name)) }
      @destination.join(LAST_UPDATED_FILE).write(timestamp.iso8601)
      FileUtils.rm_rf(staging)
      new_files
    end

    def visible_files(directory)
      Dir.children(directory).reject { |name| name.start_with?('.') }.select { |name| directory.join(name).file? }
    end
  end
end
