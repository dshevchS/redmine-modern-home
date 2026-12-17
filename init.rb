# frozen_string_literal: true

require_relative 'lib/modern_home'

Redmine::Plugin.register :modern_home do
  name 'Modern Home Dashboard'
  author 'Denys Shevchenko'
  description 'Modernes Startseiten-Dashboard mit Schnellzugriff, persönlicher Hauptfarbe (Corporate Design), Hervorhebung ungelesener Tickets und automatischer Status-Logik.'
  version '0.2.0'
  url 'https://github.com/dshevchS/redmine-modern-home'
  author_url 'https://github.com/dshevchS'
  requires_redmine '7.0.0'
end

install_modern_home_patches = lambda do
  require_dependency 'my_helper'
  require_dependency 'issue'
  require_dependency 'issues_controller'
  require_dependency 'user_preference'

  MyHelper.prepend(ModernHome::MyHelperPatch) unless MyHelper.ancestors.include?(ModernHome::MyHelperPatch)
  Issue.include(ModernHome::IssueAssignmentTracking) unless Issue.ancestors.include?(ModernHome::IssueAssignmentTracking)
  Issue.include(ModernHome::IssueDoneRatioStatus) unless Issue.ancestors.include?(ModernHome::IssueDoneRatioStatus)
  IssuesController.include(ModernHome::IssueReadTracking) unless IssuesController.ancestors.include?(ModernHome::IssueReadTracking)
  UserPreference.include(ModernHome::UserPreferencePatch) unless UserPreference.ancestors.include?(ModernHome::UserPreferencePatch)
end

Rails.application.config.to_prepare(&install_modern_home_patches)
install_modern_home_patches.call
