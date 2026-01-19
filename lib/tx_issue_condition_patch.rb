require_dependency 'issue'

module TxIssueConditionPatch
  def self.included(base)
    base.class_eval do
      include InstanceMethods
    end
  end
  
  module InstanceMethods
    
    def condition
      tag = conditions_array
      return nil unless tag
      
      return ActionView::Base.full_sanitizer.sanitize(tag.first.to_s)
    end

    def conditions_array
      issues = self_and_descendants.to_a

      messages = issues.map { |issue| check_issue_condition(issue, root_id: self.id) }.compact

      if self.due_date.present?
        children = issues.select { |i| i.id != self.id && i.due_date && i.due_date > self.due_date }
        messages << "하위이슈 최대 기한 초과" if children.any?
      end

      messages
    end
    
    private

    def check_issue_condition(issue, root_id:)
      
      is_root = (issue.id == root_id)

      if is_root
        return nil if issue.tracker.is_exception?
      else
        return nil if issue.tracker.is_exception? || issue.tracker.is_sidejob?
      end

      return nil if IssueStatus.is_implemented?(issue.status_id) ||
                    IssueStatus.is_discarded?(issue.status_id) ||
                    IssueStatus.is_postponed?(issue.status_id)

      if Setting.plugin_redmine_tx_issue_condition['disable_date_check'] != '1' then
        return prefix_child(issue, "완료일정 미기재", is_root) unless issue.due_date
        return prefix_child(issue, "시작일정 미기재", is_root) if issue.start_date.blank? && IssueStatus.is_new?(issue.status_id)
      end
      
      if Setting.plugin_redmine_tx_issue_condition['disable_estimated_hours_check'] != '1' then
        return prefix_child(issue, "추정시간 미기재", is_root) if issue.estimated_hours.blank? &&
                                                              !issue.tracker.is_sidejob? &&
                                                              !issue.tracker.is_exception?
      end

      return prefix_child(issue, "담당자 미배정", is_root) if issue.assigned_to_id.blank? || issue.assigned_to.class != User

      if issue.due_date.present? && issue.due_date < Date.today
        return prefix_child(issue, "#{(Date.today - issue.due_date).to_i}일 지연", is_root)
      end

      tracker_ids = Tracker.sidejob_trackers_ids + Tracker.exception_trackers_ids

      if ( !tracker_ids.include?( issue.tracker_id ) && issue.assigned_to_id.present? && issue.start_date.present? && issue.due_date.present? )
        status_ids = IssueStatus.in_progress_ids + IssueStatus.new_ids
        review_status_ids = IssueStatus.in_review_ids
        issues = Issue.where(status_id: status_ids)
                      .where.not(status_id: review_status_ids)
                      .where.not(tracker_id: tracker_ids)
                      .where(assigned_to_id: issue.assigned_to_id)
                      .where.not(start_date: nil)
                      .where.not(due_date: nil)

        if Setting.plugin_redmine_tx_issue_condition['disable_overwork_check'] != '1' then
          Range.new([(issue.start_date || Date.today), Date.today].max, issue.due_date).each do |date|
            total_estimated_hours = issues
              .select { |i| i.start_date <= date && i.due_date >= date }
              .map { |i| i.estimated_hours ? [i.estimated_hours, 8].min : 8 }
              .sum

            if total_estimated_hours > 8
              return prefix_child(issue, "#{issue.assigned_to.name} 업무량 초과 (#{date.strftime('%m/%d')} : 총#{total_estimated_hours.to_i}시간)", is_root)
            end
          end
        end

        if Setting.plugin_redmine_tx_issue_condition['disable_delayed_check'] != '1' then
          if issues.any? { |i| i.due_date < Date.today && status_ids.include?(i.status_id) }
            return prefix_child(issue, "#{issue.assigned_to.name} 미완료 지연 일감 존재", is_root)
          end
        end
      end

      nil
    end

    def prefix_child(issue, message, is_root)
      is_root ? message : "<a class='issue' href='/issues/#{issue.id}'>##{issue.id}</a> : #{message}"
    end
  end
end

unless Issue.included_modules.include?(TxIssueConditionPatch)
  Issue.send(:include, TxIssueConditionPatch)
end
