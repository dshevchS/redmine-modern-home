# frozen_string_literal: true

module ModernHome
  class IssueAssignmentNotice < ActiveRecord::Base
    self.table_name = 'modern_home_issue_assignment_notices'

    belongs_to :issue
    belongs_to :user
  end
end
