require "test_helper"

class ChildFlowTest < ActionDispatch::IntegrationTest
  setup do
    @child   = users(:user)
    @profile = child_profiles(:one)
    @card    = sticker_cards(:one)
  end

  test "child layout renders one shared confirm dialog" do
    sign_in_as @child
    get child_dashboard_path

    assert_response :success
    assert_select "dialog#confirm-dialog", count: 1
  end

  test "a child whose sticker profile went missing still reaches their own page" do
    @profile.destroy!
    sign_in_as @child, follow_redirect: false

    get root_path
    follow_redirect!

    assert_response :success
  end

  # Scenario 13: Child views dashboard with sticker card
  test "child views dashboard showing active sticker card and progress" do
    sign_in_as @child
    get child_dashboard_path

    assert_response :success
    assert_select "ul.stickers"
    assert_select "progress[aria-label=?]", I18n.t("child.dashboard.earned", current: 0, total: 2)
  end

  test "a penalty adds an empty square to the child card and draws no cross" do
    card = child_profiles(:three).active_sticker_card
    card.stickers.create!(kind: :negative)
    sign_in_as users(:user_three)

    get child_dashboard_path

    assert_select "ul.stickers > li", count: 4
    assert_select "ul.stickers > li.positive", count: 2
    assert_select "ul.stickers > li.empty", count: 2
    assert_select "ul.stickers > li.empty", text: /\S/, count: 0
    assert_select "ul.stickers > li.negative", count: 0
    assert_select "ul.stickers", text: /❌/, count: 0
  end

  test "a child with only a penalty sees empty squares and no cross" do
    @card.stickers.positive.destroy_all
    sign_in_as @child

    get child_dashboard_path

    assert_select "ul.stickers > li", count: 2
    assert_select "ul.stickers > li.empty", count: 2
    assert_select "ul.stickers", text: /❌/, count: 0
  end

  test "earned stickers fill the squares oldest first" do
    @card.stickers.positive.destroy_all
    @card.stickers.create!(kind: :positive, emoji: "🌈", created_at: 2.days.ago)
    @card.stickers.create!(kind: :negative, created_at: 1.day.ago)
    @card.stickers.create!(kind: :positive, emoji: "🦄")
    sign_in_as @child

    get child_dashboard_path

    assert_select "ul.stickers > li:nth-child(1)", text: "🌈"
    assert_select "ul.stickers > li:nth-child(2)", text: "🦄"
    assert_select "ul.stickers > li.empty", count: 1
    assert_select "ul.stickers", text: /❌/, count: 0
  end

  test "viewing the dashboard exposes completed card ids" do
    2.times { @card.stickers.create!(kind: :positive) }
    sign_in_as @child

    get child_dashboard_path

    assert_select "div[data-confetti-completed-card-ids-value=?]", [ @card.id ].to_json
  end

  test "revisiting the dashboard still reports the same completed card ids" do
    2.times { @card.stickers.create!(kind: :positive) }
    sign_in_as @child

    get child_dashboard_path
    get child_dashboard_path

    assert_select "div[data-confetti-completed-card-ids-value=?]", [ @card.id ].to_json
  end

  test "a child back the next day sees the stickers given since their last visit, oldest first" do
    sign_in_as @child
    get child_dashboard_path
    travel 1.day
    @card.stickers.create!(kind: :positive, emoji: "🌟", giver: users(:parent))
    @card.stickers.create!(kind: :negative, giver: users(:parent), note: "Shouting")

    get child_dashboard_path

    assert_select "##{dom_id(@profile, :notifications)} article", count: 2
    assert_select "##{dom_id(@profile, :notifications)} article:first-child[role=status]", text: /🌟/
    assert_select "##{dom_id(@profile, :notifications)} article:last-child[role=alert]", text: /Shouting/
  end

  test "a child sees no sticker notifications on their first visit" do
    sign_in_as @child

    get child_dashboard_path

    assert_select "##{dom_id(@profile, :notifications)} article", count: 0
  end

  test "child dashboard shows card goal as read-only text" do
    sign_in_as @child
    get child_dashboard_path

    assert_response :success
    assert_select "##{dom_id(@profile, :card)}" do
      assert_select "p", text: /New bike/
      assert_select "input[name*='goal']", count: 0
    end
  end

  test "child dashboard shows nothing for goal when card goal is blank" do
    @card.update_column(:goal, nil)

    sign_in_as @child
    get child_dashboard_path

    assert_response :success
    assert_select "##{dom_id(@profile, :card)} p", text: /Saving for/, count: 0
  end

  test "a completed card that already received its reward is not offered for confetti" do
    2.times { @card.stickers.create!(kind: :positive) }
    @card.reload.update!(reward_given: true)
    still_open_card = @profile.active_sticker_card
    still_open_card.stickers.create!(kind: :positive)
    sign_in_as @child

    get child_dashboard_path

    assert_select "div[data-confetti-completed-card-ids-value=?]", [ still_open_card.id ].to_json
  end

  test "child dashboard has a single main landmark" do
    sign_in_as @child
    get child_dashboard_path

    assert_response :success
    assert_select "main", count: 1
  end

  # Scenario 14: child with zakgeld owed sees how many times they're owed
  test "child dashboard shows zakgeld as owed when a period is unpaid" do
    sign_in_as @child
    get child_dashboard_path

    assert_allowance_detail "Pocket money", /1 payment still owed/
  end

  # Scenario 15: child with an allowance up to date sees no owed count
  test "child dashboard shows kleedgeld as up to date when nothing is owed" do
    sign_in_as @child
    get child_dashboard_path

    assert_allowance_detail "Clothing allowance", /Up to date/
  end

  # Scenario 16: child with no allowances sees no allowance section at all
  test "child dashboard shows no allowance section when none are configured" do
    child_without_allowances = users(:user_two)
    sign_in_as child_without_allowances

    get child_dashboard_path

    assert_select "dt", text: /Pocket money/, count: 0
    assert_select "dt", text: /Clothing allowance/, count: 0
  end

  # Scenario 17: zakgeld and kleedgeld owed counts are shown distinctly, not merged
  test "child dashboard shows zakgeld and kleedgeld owed counts independently" do
    sign_in_as @child
    get child_dashboard_path

    assert_allowance_detail "Pocket money", /1 payment still owed/
    assert_allowance_detail "Clothing allowance", /Up to date/
  end
end
