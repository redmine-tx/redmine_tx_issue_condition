require_dependency 'issue_query'

module TxIssueConditionQueryPatch
  def self.included(base)
    base.class_eval do
      # Override the initialize_available_filters method
      alias_method :initialize_available_filters_without_tx_issue_condition, :initialize_available_filters
      alias_method :initialize_available_filters, :initialize_available_filters_with_tx_issue_condition
      
      # Override the issues method to filter by condition
      alias_method :issues_without_tx_issue_condition, :issues
      alias_method :issues, :issues_with_tx_issue_condition
    end
  end

  def initialize_available_filters_with_tx_issue_condition
    initialize_available_filters_without_tx_issue_condition
    
    # Add condition filter as a text filter
    add_available_filter(
      "condition",
      :type => :text,
      :name => l(:field_health)
    )
  end
  
  # SQL 쿼리에서는 condition 필터를 무시 (DB 컬럼이 아니므로)
  def sql_for_condition_field(field, operator, value)
    # 빈 조건을 반환하여 SQL 쿼리에서 제외
    "1=1"
  end
  
  # issues 메서드를 오버라이드하여 Ruby 레벨에서 필터링
  def issues_with_tx_issue_condition(options={})
    issues = issues_without_tx_issue_condition(options)
    
    # condition 필터가 있는 경우에만 처리
    if has_filter?("condition")
      operator = operator_for("condition")
      values = values_for("condition")
      
      issues = issues.select do |issue|
        condition_value = issue.condition.to_s
        
        case operator
        when "~"  # contains
          values.any? { |v| condition_value.include?(v) }
        when "!~" # doesn't contain
          values.none? { |v| condition_value.include?(v) }
        when "^"  # starts with
          values.any? { |v| condition_value.start_with?(v) }
        when "$"  # ends with
          values.any? { |v| condition_value.end_with?(v) }
        when "="  # is
          values.any? { |v| condition_value == v }
        when "!"  # is not
          values.none? { |v| condition_value == v }
        when "!*" # none (empty)
          condition_value.blank?
        when "*"  # any (not empty)
          condition_value.present?
        else
          true
        end
      end
    end
    
    issues
  end
end

# Apply the patch
unless IssueQuery.included_modules.include?(TxIssueConditionQueryPatch)
  IssueQuery.send(:include, TxIssueConditionQueryPatch)
end
