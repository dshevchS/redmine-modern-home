# frozen_string_literal: true

module ModernHome
  class ViewHooks < Redmine::Hook::ViewListener
    def view_layouts_base_html_head(_context = {})
      javascript_include_tag 'modern_home', plugin: 'modern_home' if User.current.logged?
    end

    def view_issues_form_details_bottom(context = {})
      issue = context[:issue]
      user = User.current
      return unless issue&.new_record? && issue.assigned_to_id.blank? && user.logged?
      return unless issue.assignable_users.include?(user)

      content_tag(:span, '', class: 'modern-home-default-assignee', data: {user_id: user.id}, hidden: true)
    end
  end
end
