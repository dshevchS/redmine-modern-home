# frozen_string_literal: true

module ModernHome
  module IssueReadTracking
    def self.included(base)
      base.after_action :mark_modern_home_assignment_notice_read, only: :show
    end

    private

    def mark_modern_home_assignment_notice_read
      return unless response.successful? && @issue && User.current.logged?
      return unless @issue.assigned_to == User.current
      return unless ModernHome::IssueAssignmentNotice.available?

      ModernHome::IssueAssignmentNotice
        .where(user_id: User.current.id, issue_id: @issue.id, read_at: nil)
        .update_all(read_at: Time.current, updated_at: Time.current)
    end
  end
end
