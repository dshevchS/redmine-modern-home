# frozen_string_literal: true

class CreateModernHomeIssueAssignmentNotices < ActiveRecord::Migration[4.2]
  def change
    create_table :modern_home_issue_assignment_notices do |t|
      t.integer :user_id, null: false
      t.integer :issue_id, null: false
      t.datetime :assigned_at, null: false
      t.datetime :read_at
      t.timestamps null: false
    end

    add_index :modern_home_issue_assignment_notices, [:user_id, :issue_id],
              unique: true, name: 'idx_modern_home_notices_on_user_and_issue'
  end
end
