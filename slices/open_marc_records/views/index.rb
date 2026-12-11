# frozen_string_literal: true
module OpenMarcRecords
  module Views
    class Index < Hanami::View
      include Deps["repos.marc_files"]
      Shared::UseAppLayout.new.call(config)

      expose :files do
        marc_files.list
      end

      expose :last_updated do
        marc_files.last_updated
      end
    end
  end
end
