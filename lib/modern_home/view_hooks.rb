# frozen_string_literal: true

module ModernHome
  class ViewHooks < Redmine::Hook::ViewListener
    render_on :view_my_account_preferences, partial: 'hooks/modern_home/my_account_preferences'

    def view_layouts_base_html_head(_context = {})
      return unless User.current.logged?

      tags = [javascript_include_tag('modern_home', plugin: 'modern_home')]
      color_entry = ModernHome::CorporateColors.for_user(User.current)
      tags << content_tag(:style, ModernHome::CorporateColors.css_rules_for(color_entry).html_safe, id: 'modern-home-user-color')
      safe_join(tags, "\n")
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
