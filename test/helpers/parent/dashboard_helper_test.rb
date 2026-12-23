require "test_helper"

class Parent::DashboardHelperTest < ActionView::TestCase
  setup do
    @child = child_profiles(:one)
  end

  test "dashboard_status_line returns nil with nothing ready or owed" do
    assert_nil dashboard_status_line(child_profiles(:three), ready_cards: 0)
  end

  test "dashboard_status_line returns the ready-cards part alone" do
    assert_equal "1 card ready to reward!", dashboard_status_line(child_profiles(:two), ready_cards: 1)
  end

  test "dashboard_status_line returns one owed part alone" do
    assert_equal "💰 €5.00 pocket money", dashboard_status_line(@child, ready_cards: 0)
  end

  test "dashboard_status_line prefixes the count for several owed periods" do
    allowances(:zakgeld_one).allowance_periods.create!(due_on: Date.today - 1)

    assert_equal "💰 2× €5.00 pocket money", dashboard_status_line(@child.reload, ready_cards: 0)
  end

  test "dashboard_status_line joins ready cards and two owed kinds with a dot" do
    child = child_profiles(:two)
    { zakgeld: 500, kleedgeld: 3000 }.each do |kind, cents|
      allowance = child.allowances.create!(kind: kind, amount_cents: cents, frequency: :weekly,
                                           due_day: 5, next_due_on: Date.today + 7)
      allowance.allowance_periods.create!(due_on: Date.today)
    end

    assert_equal "1 card ready to reward! · 💰 €5.00 pocket money · 💰 €30.00 clothing allowance",
                 dashboard_status_line(child.reload, ready_cards: 1)
  end

  test "dashboard_status_line formats the amount in Dutch" do
    I18n.with_locale(:nl) { assert_equal "💰 € 5,00 zakgeld", dashboard_status_line(@child, ready_cards: 0) }
  end

  test "dashboard_status_line formats the amount in Italian" do
    I18n.with_locale(:it) { assert_equal "💰 5,00 € paghetta", dashboard_status_line(@child, ready_cards: 0) }
  end
end
