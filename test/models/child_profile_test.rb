require "test_helper"
require "turbo/broadcastable/test_helper"

class ChildProfileTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper
  include Rails.application.routes.url_helpers

  test "creating a child profile auto-creates an initial sticker card" do
    # Use a parent user so the User after_create callback does NOT fire,
    # letting us test the ChildProfile callback in isolation.
    user = User.create!(name: "Test Parent", email: "testparent@example.com", password: "password", role: :parent)
    profile = ChildProfile.create!(user: user)

    assert_predicate profile.sticker_cards, :any?, "Expected at least one sticker_card to be created"
  end

  test "active sticker card provisions one for legacy profiles" do
    user = User.create!(name: "Legacy Profile", email: "legacyprofile@example.com", password: "password", role: :parent)
    profile = ChildProfile.create!(user: user)
    profile.sticker_cards.destroy_all

    assert_difference -> { profile.sticker_cards.count }, +1 do
      assert_predicate profile.active_sticker_card, :persisted?
    end
  end

  test "it is the birthday on the birthdate in a later year" do
    profile = child_profiles(:one)
    profile.birthdate = Date.new(2015, 6, 15)

    assert profile.birthday?(on: Date.new(2026, 6, 15))
    assert_not profile.birthday?(on: Date.new(2026, 6, 16))
    assert_not profile.birthday?(on: Date.new(2015, 6, 15))
  end

  test "without a birthdate it is never a birthday" do
    profile = child_profiles(:one)
    profile.birthdate = nil

    assert_not profile.birthday?(on: Date.new(2026, 6, 15))
  end

  test "a 29 February birthday falls on 28 February in a non-leap year" do
    profile = child_profiles(:one)
    profile.birthdate = Date.new(2016, 2, 29)

    assert profile.birthday?(on: Date.new(2027, 2, 28))
    assert_not profile.birthday?(on: Date.new(2027, 3, 1))
    assert profile.birthday?(on: Date.new(2028, 2, 29))
    assert_not profile.birthday?(on: Date.new(2028, 2, 28))
  end

  test "rewardable cards count adds no profile queries" do
    user = User.create!(name: "Kid", email: "kid_#{SecureRandom.hex(4)}@example.com",
      password: "password", role: :child)
    profile = user.child_profile
    profile.update!(birthdate: Date.new(2015, 6, 15))
    2.times { profile.sticker_cards.create! }
    profile = ChildProfile.find(profile.id)
    queries = []
    counter = ->(*, payload) { queries << payload[:sql] if payload[:sql].match?(/FROM "child_profiles"/) }

    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { profile.rewardable_sticker_cards_count }

    assert_empty queries
  end

  test "sticker goal is required" do
    profile = child_profiles(:one)
    profile.sticker_goal = nil

    assert_not profile.valid?
    assert_includes profile.errors[:sticker_goal], "can't be blank"
  end

  test "lowering sticker goal runs card completion workflow" do
    user = User.create!(name: "Goal Change Child", email: "goal-change@example.com", password: "password", role: :child)
    profile = user.child_profile
    profile.update!(sticker_goal: 3)
    card = profile.active_sticker_card
    2.times { card.stickers.create!(kind: :positive) }

    assert_difference -> { profile.sticker_cards.count }, +1 do
      profile.update!(sticker_goal: 2)
    end

    assert_not_nil card.reload.completed_at
  end

  test "changing sticker goal updates only the active unfinished card" do
    user = User.create!(name: "Active Goal Change", email: "active-goal-change@example.com", password: "password",
role: :child)
    profile = user.child_profile
    profile.update!(sticker_goal: 1)

    completed_card = profile.active_sticker_card
    completed_card.stickers.create!(kind: :positive)
    active_card = profile.active_sticker_card

    profile.update!(sticker_goal: 4)

    assert_equal 1, completed_card.reload.sticker_goal
    assert_equal 4, active_card.reload.sticker_goal
  end

  test "updating default goal propagates to active card when card goal is not overridden" do
    user = User.create!(name: "Goal Sync Child", email: "goal-sync@example.com", password: "password", role: :child)
    profile = user.child_profile
    card = profile.active_sticker_card

    profile.update!(goal: "New bike")

    assert_equal "New bike", card.reload.goal
  end

  test "updating default goal does not change active card goal when card goal was overridden" do
    user = User.create!(name: "Goal Override Child", email: "goal-override@example.com", password: "password",
role: :child)
    profile = user.child_profile
    card = profile.active_sticker_card
    card.update!(goal: "€2,50", goal_overridden: true)

    profile.update!(goal: "New bike")

    assert_equal "€2,50", card.reload.goal
  end

  test "new card inherits default goal from child profile" do
    user = User.create!(name: "Goal Inherit Child", email: "goal-inherit@example.com", password: "password",
role: :child)
    profile = user.child_profile
    profile.update!(goal: "New bike")

    new_card = profile.sticker_cards.create!

    assert_equal "New bike", new_card.goal
    assert_not new_card.goal_overridden
  end

  test "rewardable sticker cards count is zero when nothing awaits reward" do
    user = User.create!(name: "No Rewardable Cards Child", email: "no-rewardable-cards@example.com",
password: "password", role: :child)
    profile = user.child_profile

    assert_equal 0, profile.rewardable_sticker_cards_count
  end

  test "rewardable sticker cards count reflects every completed, unrewarded card" do
    user = User.create!(name: "Two Rewardable Cards Child", email: "two-rewardable-cards@example.com",
password: "password", role: :child)
    profile = user.child_profile
    profile.update!(sticker_goal: 1)

    2.times { profile.active_sticker_card.stickers.create!(kind: :positive) }

    assert_equal 2, profile.rewardable_sticker_cards_count
  end

  test "display sticker card returns active card when completed card awaits reward" do
    user = User.create!(name: "Display Card Child", email: "display-card@example.com", password: "password",
role: :child)
    profile = user.child_profile
    profile.update!(sticker_goal: 1)
    completed_card = profile.active_sticker_card

    completed_card.stickers.create!(kind: :positive)

    assert_not_equal completed_card, profile.active_sticker_card
    assert_equal profile.active_sticker_card, profile.display_sticker_card
  end

  test "broadcast_card_refresh sends the dashboard progress with mark rewarded when a card is ready" do
    profile = child_profiles(:two)

    streams = capture_turbo_stream_broadcasts(profile) { profile.broadcast_card_refresh }

    assert_not_nil dashboard_progress_stream(streams, profile).at_css(reward_form_selector(profile)),
                   "Expected the dashboard progress broadcast to hold the mark rewarded form"
  end

  test "broadcast_card_refresh sends the dashboard progress without mark rewarded when no card is ready" do
    profile = child_profiles(:one)

    streams = capture_turbo_stream_broadcasts(profile) { profile.broadcast_card_refresh }

    assert_nil dashboard_progress_stream(streams, profile).at_css(reward_form_selector(profile)),
               "Expected the dashboard progress broadcast to hold no mark rewarded form"
  end

  test "broadcast_card_refresh never replaces the dashboard row" do
    profile = child_profiles(:two)

    streams = capture_turbo_stream_broadcasts(profile) { profile.broadcast_card_refresh }

    assert_not_includes streams.map { |stream| stream["target"] }, dom_id(profile, :dashboard_row)
  end

  test "owing_allowances returns the owed kinds" do
    assert_equal [ allowances(:zakgeld_one) ], child_profiles(:one).owing_allowances
  end

  test "owing_allowances skips an allowance whose periods are all given" do
    allowance_periods(:owed_period_one).update!(given: true)

    assert_empty child_profiles(:one).reload.owing_allowances
  end

  test "owing_allowances lists pocket money before clothing money" do
    allowances(:kleedgeld_one).allowance_periods.create!(due_on: Date.today)

    assert_equal %w[zakgeld kleedgeld], child_profiles(:one).reload.owing_allowances.map(&:kind)
  end

  test "owing_allowances is empty without allowances" do
    assert_empty child_profiles(:three).owing_allowances
  end

  private

  def dashboard_progress_stream(streams, profile)
    streams.find { |stream| stream["target"] == dom_id(profile, :dashboard_progress) }
  end

  def reward_form_selector(profile)
    "form[action='#{parent_child_reward_path(profile)}']"
  end

  def dom_id(...)
    ActionView::RecordIdentifier.dom_id(...)
  end
end
