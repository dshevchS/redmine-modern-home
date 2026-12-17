# frozen_string_literal: true

require_relative 'lib/modern_home'

Redmine::Plugin.register :modern_home do
  name 'Modern Home Dashboard'
  author 'Denys Shevchenko'
  description 'Modernes Startseiten-Dashboard mit Schnellzugriff, Hervorhebung ungelesener Tickets auf „Meine Seite“ und automatischer Bearbeiter-Vorauswahl.'
  version '0.1.0'
  url 'https://github.com/dshevchS/redmine-modern-home'
  author_url 'https://github.com/dshevchS'
  requires_redmine '7.0.0'
end

install_modern_home_patches = lambda do
  require_dependency 'my_helper'
  require_dependency 'issue'
  require_dependency 'issues_controller'

  MyHelper.prepend(ModernHome::MyHelperPatch) unless MyHelper.ancestors.include?(ModernHome::MyHelperPatch)
  Issue.include(ModernHome::IssueAssignmentTracking) unless Issue.ancestors.include?(ModernHome::IssueAssignmentTracking)
  IssuesController.include(ModernHome::IssueReadTracking) unless IssuesController.ancestors.include?(ModernHome::IssueReadTracking)
end

Rails.application.config.to_prepare(&install_modern_home_patches)
install_modern_home_patches.call
