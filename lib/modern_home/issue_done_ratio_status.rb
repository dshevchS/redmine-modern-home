# frozen_string_literal: true

module ModernHome
  module IssueDoneRatioStatus
    PREFERRED_OPEN_DONE_NAMES = %w[erledigt].freeze
    FALLBACK_OPEN_DONE_NAMES = %w[gelöst geloest resolved done].freeze

    def self.included(base)
      base.before_save :apply_modern_home_done_status_on_full_ratio, prepend: true
    end

    private

    def apply_modern_home_done_status_on_full_ratio
      return unless done_ratio.to_i == 100
      return unless new_record? || will_save_change_to_done_ratio?

      if new_record?
        return if status.present? && default_status.present? && status_id != default_status.id
      else
        return if will_save_change_to_status_id?
      end

      return if status&.is_closed?

      target_status = find_modern_home_open_done_status
      return if target_status.nil? || target_status.id == status_id

      self.status = target_status
    end

    def find_modern_home_open_done_status
      open_statuses = IssueStatus.where(is_closed: false).order(:position).to_a
      if tracker
        allowed_ids = tracker.issue_status_ids
        open_statuses.select! { |s| allowed_ids.include?(s.id) } if allowed_ids.present?
      end

      PREFERRED_OPEN_DONE_NAMES.each do |wanted|
        match = open_statuses.find { |s| s.name.to_s.strip.casecmp?(wanted) }
        return match if match
      end

      FALLBACK_OPEN_DONE_NAMES.each do |wanted|
        match = open_statuses.find { |s| s.name.to_s.strip.casecmp?(wanted) }
        return match if match
      end

      nil
    end
  end
end
