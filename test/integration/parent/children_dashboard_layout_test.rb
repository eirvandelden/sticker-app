require "test_helper"

class Parent::ChildrenDashboardLayoutTest < ActionDispatch::IntegrationTest
  setup do
    @parent = users(:parent)
  end

  test "dashboard shows each child's progress and give sticker/penalty actions, without goal or allowance controls" do
    child = child_profiles(:one)
    sign_in_as @parent

    get parent_children_path

    assert_response :success
    assert_select "progress"
    assert_select "form[action=?]", parent_child_card_goal_path(child), count: 0
    assert_select "main a[href=?]", "#{parent_child_path(child)}?from=children.overview"
  end

  test "dashboard shows mark rewarded only in the row of a child with a card ready to reward" do
    ready_child = child_profiles(:two)
    child_without_ready_card = child_profiles(:one)
    sign_in_as @parent

    get parent_children_path

    assert_response :success
    assert_select "##{dom_id(ready_child, :dashboard_row)} form[action=?]", parent_child_reward_path(ready_child)
    assert_select "form[action=?]", parent_child_reward_path(child_without_ready_card), count: 0
  end

  test "dashboard row shows the owed allowance and a give button with the amount" do
    child = child_profiles(:one)
    sign_in_as @parent

    get parent_children_path

    assert_select "##{dom_id(child, :reward_badge)}", text: "💰 €5.00 pocket money"
    assert_select "##{dom_id(child, :dashboard_row)} form[action=?] button",
                  parent_child_allowance_payments_path(child), text: "💰 €5.00"
    assert_select "##{dom_id(child, :dashboard_row)} button[aria-label=?]", "Give €5.00 pocket money"
  end

  test "dashboard status line joins ready cards and owed allowance" do
    child = child_profiles(:two)
    owe_allowance child, :zakgeld, periods: 1
    sign_in_as @parent

    get parent_children_path

    assert_select "##{dom_id(child, :reward_badge)}", text: "1 card ready to reward! · 💰 €5.00 pocket money"
    assert_select "##{dom_id(child, :dashboard_row)} form[action=?]", parent_child_reward_path(child)
    assert_select "##{dom_id(child, :dashboard_row)} form[action=?]", parent_child_allowance_payments_path(child)
  end

  test "giving from the dashboard pays one period and the line counts down" do
    child = child_profiles(:one)
    child.zakgeld.allowance_periods.create!(due_on: Date.today - 1)
    sign_in_as @parent

    get parent_children_path

    assert_select "##{dom_id(child, :reward_badge)}", text: "💰 2× €5.00 pocket money"
    assert_select "##{dom_id(child, :dashboard_row)} form[action=?] input[type=hidden][name=kind][value=zakgeld]",
                  parent_child_allowance_payments_path(child)

    post parent_child_allowance_payments_path(child), params: { kind: "zakgeld" }
    follow_redirect!

    assert_select "##{dom_id(child, :reward_badge)}", text: "💰 €5.00 pocket money"
  end

  test "dashboard row shows only owed kinds" do
    child = child_profiles(:one)
    sign_in_as @parent

    get parent_children_path

    assert_select "##{dom_id(child, :dashboard_row)} form[action=?]",
                  parent_child_allowance_payments_path(child), count: 1
    assert_select "##{dom_id(child, :reward_badge)}", text: /clothing/, count: 0
  end

  test "dashboard row without anything owed has no give button" do
    child = child_profiles(:three)
    sign_in_as @parent

    get parent_children_path

    assert_select "##{dom_id(child, :reward_badge)}", count: 0
    assert_select "##{dom_id(child, :dashboard_row)} form[action=?]",
                  parent_child_allowance_payments_path(child), count: 0
  end

  test "child page shows goal form, allowance status and history link" do
    child = child_profiles(:one)
    sign_in_as @parent

    get parent_child_path(child)

    assert_response :success
    assert_select "form[action=?]", parent_child_card_goal_path(child)
    assert_select "a[href=?]", parent_child_history_path(child)
  end

  test "child page shows mark rewarded button when their sticker card is ready to reward" do
    child = child_profiles(:two)
    sign_in_as @parent

    get parent_child_path(child)

    assert_response :success
    assert_select "form[action=?]", parent_child_reward_path(child)
  end

  private

  def owe_allowance(child, kind, periods:)
    allowance = child.allowances.create!(kind: kind, amount_cents: 500, frequency: :weekly, due_day: 5,
                                         next_due_on: Date.today + 7)
    periods.times { |index| allowance.allowance_periods.create!(due_on: Date.today - index) }
    allowance
  end
end
