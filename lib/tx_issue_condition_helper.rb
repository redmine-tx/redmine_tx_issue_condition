module TxIssueConditionHelper
  class Hooks < Redmine::Hook::ViewListener
    render_on :view_issues_show_details_bottom, partial: 'issues/tx_issue_condition'
  end
end