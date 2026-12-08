# frozen_string_literal: true

module ModernHome
  class IssueAssignmentNotice < ActiveRecord::Base
    self.table_name = 'modern_home_issue_assignment_notices'

    belongs_to :issue
    belongs_to :user

    def self.available?
      return true if @available

      @available = connection.data_source_exists?(table_name)
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::StatementInvalid
      false
    end
  end
end
