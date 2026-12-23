# Builds the status line of a child's row on the parent dashboard.
# @rbs module-self: ActionView::Base
module Parent::DashboardHelper
  # i18n-tasks-use t("parent.dashboard.allowance_owed.zakgeld")
  # i18n-tasks-use t("parent.dashboard.allowance_owed.kleedgeld")

  # Joins the ready-cards part and one part per owing allowance with " · "; nil when there is neither.
  # @rbs (ChildProfile child) -> String?
  def dashboard_status_line(child)
    parts = [ ready_cards_part(child), *child.owing_allowances.map { |allowance| owed_part(allowance) } ]
    parts.compact.join(" · ").presence
  end

  private

  # @rbs (ChildProfile child) -> String?
  def ready_cards_part(child)
    ready = child.rewardable_sticker_cards_count
    t("parent.dashboard.rewardable_cards", count: ready) if ready.positive?
  end

  # @rbs (Allowance allowance) -> String
  def owed_part(allowance)
    t("parent.dashboard.allowance_owed.#{allowance.kind}",
      count: allowance.owed_periods.size, amount: number_to_currency(allowance.period_amount))
  end
end
