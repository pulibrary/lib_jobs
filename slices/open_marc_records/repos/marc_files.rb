# frozen_string_literal: true
module OpenMarcRecords
  module Repos
    # This repository provides access to Marc files on disk
    class MarcFiles
      include Deps['settings']
      include Dry::Monads[:maybe]

      # Written by AlmaOpenData::RefreshJob when it publishes a new set
      LAST_UPDATED_FILE = '.last_updated'

      # Hidden entries (the last-updated marker, the refresh job's staging
      # folder) are not offered for download
      def list
        @list ||= Dir.children(directory_name)
                     .reject { |name| name.start_with?('.') }
                     .select { |name| File.file?(File.join(directory_name, name)) }
                     .sort_by { |name| name.scan(/\d+/).map(&:to_i) }
      end

      def get_file_path(id)
        if id < list.length
          Some(Hanami.app.root.join(directory_name, list[id]))
        else
          None()
        end
      end

      # When the current set was published, or nil if that is unknown
      def last_updated
        marker = File.join(directory_name, LAST_UPDATED_FILE)
        Time.zone.parse(File.read(marker).strip) if File.exist?(marker)
      end

      private

      def directory_name
        settings.open_marc_records_location
      end
    end
  end
end
