# Builds the status line of a child's row on the parent dashboard.
# @rbs module-self: ActionView::Base
module Parent::DashboardHelper
  # i18n-tasks-use t("parent.dashboard.allowance_owed.zakgeld")
  # i18n-tasks-use t("parent.dashboard.allowance_owed.kleedgeld")

  # Joins the ready-cards part and one part per owing allowance with " · "; nil when there is neither.
  # Takes the ready-card count from the caller, which needs it too, so the cards are counted once.
  # @rbs (ChildProfile child, ready_cards: Integer) -> String?
  def dashboard_status_line(child, ready_cards:)
    parts = [ ready_cards_part(ready_cards), *child.owing_allowances.map { |allowance| owed_part(allowance) } ]
    parts.compact.join(" · ").presence
  end

  private

  # @rbs (Integer ready_cards) -> String?
  def ready_cards_part(ready_cards)
    t("parent.dashboard.rewardable_cards", count: ready_cards) if ready_cards.positive?
  end

  # @rbs (Allowance allowance) -> String
  def owed_part(allowance)
    t("parent.dashboard.allowance_owed.#{allowance.kind}",
      count: allowance.owed_periods.size, amount: number_to_currency(allowance.period_amount))
  end
end
