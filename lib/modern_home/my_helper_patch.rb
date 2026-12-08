# frozen_string_literal: true

module ModernHome
  module MyHelperPatch
    def render_issuesassignedtome_block(block, settings)
      query = IssueQuery.new(:name => l(:label_assigned_to_me_issues), :user => User.current)
      query.add_filter 'assigned_to_id', '=', ['me']
      query.add_filter 'project.status', '=', ["#{Project::STATUS_ACTIVE}"]
      query.column_names = settings[:columns].presence || ['project', 'tracker', 'status', 'subject']
      query.sort_criteria = settings[:sort].presence || [['priority', 'desc'], ['updated_on', 'desc']]
      issues = query.issues

      unread_issue_ids =
        if issues.any? && ModernHome::IssueAssignmentNotice.available?
          ModernHome::IssueAssignmentNotice.where(user_id: User.current.id, issue_id: issues.map(&:id), read_at: nil).pluck(:issue_id)
        else
          []
        end

      content_tag(:div, class: 'modern-home-assigned-issues', data: {unread_issue_ids: unread_issue_ids.join(',')}) do
        render :partial => 'my/blocks/issues',
               :locals => {:query => query, :issues => issues, :block => block}
      end
    end
  end
end
