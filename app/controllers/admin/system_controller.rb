# frozen_string_literal: true

module Admin
  # System health: whether Spens works, over the last day, week or month.
  class SystemController < BaseController
    def show
      @checks = SystemChecks.new(period: params[:period])
      @results = @checks.call
      @errors = @checks.recent_errors
      @browser_errors = @checks.browser_errors
      @imports = @checks.recent_imports
      @audit_logs = AdminAuditLog.includes(:admin_user).recent.limit(5)
    end
  end
end
