# frozen_string_literal: true

module ModernHome
  module IssueAssignmentTracking
    def self.included(base)
      base.after_commit :record_modern_home_assignment_notice, on: %i[create update]
    end

    private

    def record_modern_home_assignment_notice
      return unless saved_change_to_assigned_to_id?
      return unless ModernHome::IssueAssignmentNotice.available?

      assignee = assigned_to
      notices = ModernHome::IssueAssignmentNotice.where(issue_id: id)

      unless assignee.is_a?(User)
        notices.delete_all
        return
      end

      notices.where.not(user_id: assignee.id).delete_all
      notice = ModernHome::IssueAssignmentNotice.find_or_initialize_by(user_id: assignee.id, issue_id: id)
      notice.assigned_at = Time.current
      notice.read_at = nil
      notice.save!
    end
  end
end
