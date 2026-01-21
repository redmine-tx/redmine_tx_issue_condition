Redmine::Plugin.register :redmine_tx_issue_condition do
  name 'Redmine Tx Issue Condition plugin'
  author 'KiHyun Kang'
  description 'This is a plugin for Redmine'
  version '0.0.1'
  url 'http://example.com/path/to/plugin'
  author_url 'http://example.com/about'

  settings default: { 'disable_date_check' => '1', 'disable_estimated_hours_check' => '1', 'disable_delayed_check' => '0', 'disable_overwork_check' => '0' }, partial: 'settings/tx_issue_condition_setting'
end

Rails.application.config.after_initialize do
  require_dependency File.expand_path('../lib/tx_issue_condition_helper.rb', __FILE__)
  require_dependency File.expand_path('../lib/tx_issue_condition_patch.rb', __FILE__)
  require_dependency File.expand_path('../lib/tx_issue_condition_query_patch.rb', __FILE__)

  # IssueQuery에 커스텀 컬럼 추가
  IssueQuery.available_columns += [
    ScReportHelper::CustomQueryColumn.new(:condition,
      :caption => :field_health,
      :sortable => "condition"
    )
  ]
end