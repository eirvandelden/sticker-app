require "test_helper"
require "turbo/broadcastable/test_helper"

class StickerCardTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  test "card is not completed with fewer stickers than required" do
    child = create_child(goal: 3)
    card = child.sticker_cards.create!
    card.stickers.create!(kind: :positive)

    assert_not card.completed?
  end

  test "card is completed when positive stickers meet goal" do
    child = create_child(goal: 2)
    card = child.sticker_cards.create!
    2.times { card.stickers.create!(kind: :positive) }

    assert_predicate card, :completed?
  end

  test "card stores child profile goal when created" do
    child = create_child(goal: 4)
    card = child.sticker_cards.create!

    assert_equal 4, card.sticker_goal
  end

  test "completed card remains rewardable when child profile goal increases" do
    child = create_child(goal: 1)
    card = child.active_sticker_card
    card.stickers.create!(kind: :positive)

    child.update!(sticker_goal: 2)

    assert card.reload.update(reward_given: true),
      "expected the card to save, got: #{card.errors.full_messages.to_sentence}"
  end

  test "negative stickers increase requirement" do
    child = create_child(goal: 2)
    card = child.sticker_cards.create!
    card.stickers.create!(kind: :negative)
    2.times { card.stickers.create!(kind: :positive) }

    assert_not card.completed?
    card.stickers.create!(kind: :positive)

    assert_predicate card, :completed?
  end

  test "new card is created automatically when goal is reached" do
    child = create_child(goal: 1)
    card = child.active_sticker_card

    card.stickers.create!(kind: :positive)

    assert_equal 2, child.sticker_cards.count
  end

  test "completing a card broadcasts without error" do
    child = create_child(goal: 1)
    card = child.active_sticker_card
    assert_nothing_raised { card.stickers.create!(kind: :positive) }
  end

  test "completing a card broadcasts completion flag" do
    child = create_child(goal: 1)
    card = child.active_sticker_card

    streams = capture_turbo_stream_broadcasts(child) do
      card.stickers.create!(kind: :positive)
    end

    assert_includes stream_targets(streams), dom_id(child, :completion_flag)
  end

  test "completion flag broadcast carries the id of the card that completed" do
    child = create_child(goal: 1)
    card = child.active_sticker_card

    streams = capture_turbo_stream_broadcasts(child) do
      card.stickers.create!(kind: :positive)
    end

    completion_flag_stream = streams.find { |stream| stream["target"] == dom_id(child, :completion_flag) }

    assert_equal card.id.to_s, completion_flag_stream.at_css("[data-card-id]")["data-card-id"]
  end

  test "marking reward as given broadcasts parent card refresh" do
    child = create_child(goal: 1)
    card = child.active_sticker_card
    card.stickers.create!(kind: :positive)

    streams = capture_turbo_stream_broadcasts(child) do
      card.reload.update!(reward_given: true)
    end

    assert_includes stream_targets(streams), dom_id(child, :parent_card)
  end

  test "overriding the card goal broadcasts parent card refresh" do
    child = create_child(goal: 1)
    card = child.active_sticker_card

    streams = capture_turbo_stream_broadcasts(child) do
      card.override_goal!("New bike")
    end

    assert_includes stream_targets(streams), dom_id(child, :parent_card)
  end

  test "progress total label is just the goal when there are no failures" do
    child = create_child(goal: 5)
    card = child.active_sticker_card

    assert_equal "5", card.progress_total_label
  end

  test "progress total label shows the goal and failure count separately" do
    child = create_child(goal: 5)
    card = child.active_sticker_card
    2.times { card.stickers.create!(kind: :negative) }

    assert_equal "5+2", card.progress_total_label
  end

  test "card is rewardable once completed and not yet rewarded" do
    child = create_child(goal: 1)
    card = child.active_sticker_card
    card.stickers.create!(kind: :positive)

    assert_predicate card.reload, :rewardable?
  end

  test "card is not rewardable once rewarded" do
    child = create_child(goal: 1)
    card = child.active_sticker_card
    card.stickers.create!(kind: :positive)
    card.reload.update!(reward_given: true)

    assert_not card.rewardable?
  end

  test "card is not rewardable while still in progress" do
    child = create_child(goal: 2)
    card = child.sticker_cards.create!
    card.stickers.create!(kind: :positive)

    assert_not card.rewardable?
  end

  test "a penalty on a full card takes it off the ready-to-reward list" do
    child = create_child(goal: 1)
    card = child.active_sticker_card
    card.stickers.create!(kind: :positive)

    assert_predicate card.reload, :rewardable?

    card.stickers.create!(kind: :negative)

    assert_not card.reload.rewardable?
  end

  test "reward cannot be marked if card is incomplete" do
    child = create_child(goal: 3)
    card = child.sticker_cards.create!
    card.stickers.create!(kind: :positive)

    card.reward_given = true

    assert_not card.valid?
    assert_includes card.errors[:reward_given], "can't be set unless the card is completed"
  end

  test "birthday halves goal and penalties together" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card
    2.times { card.stickers.create!(kind: :negative) }

    travel_to Time.zone.local(2026, 6, 15, 12) do
      assert_equal 6, card.required_stickers
    end
  end

  test "birthday requirement rounds down but never below one" do
    child = create_child(goal: 11, birthdate: Date.new(2015, 6, 15))
    small = create_child(goal: 1, birthdate: Date.new(2015, 6, 15))

    travel_to Time.zone.local(2026, 6, 15, 12) do
      assert_equal 5, child.active_sticker_card.required_stickers
      assert_equal 1, small.active_sticker_card.required_stickers
    end
  end

  test "the day after the birthday the normal requirement returns" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card
    2.times { card.stickers.create!(kind: :negative) }

    travel_to Time.zone.local(2026, 6, 16, 12) do
      assert_equal 12, card.required_stickers
    end
  end

  test "a card completed on the birthday stays rewardable the next day" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card

    travel_to Time.zone.local(2026, 6, 15, 12) do
      5.times { card.stickers.create!(kind: :positive) }
    end

    travel_to Time.zone.local(2026, 6, 16, 12) do
      assert_predicate card.reload, :rewardable?
    end
  end

  test "a penalty after the birthday takes a birthday-completed card off the ready-to-reward list" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card

    travel_to Time.zone.local(2026, 6, 15, 12) do
      5.times { card.stickers.create!(kind: :positive) }
    end

    travel_to Time.zone.local(2026, 6, 16, 12) do
      card.stickers.create!(kind: :negative)

      assert_not card.reload.rewardable?
      assert_equal 11, card.required_stickers
    end
  end

  test "a penalty on the birthday after completion leaves the birthday-completed card rewardable" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card

    travel_to Time.zone.local(2026, 6, 15, 12) do
      5.times { card.stickers.create!(kind: :positive) }
      card.stickers.create!(kind: :negative)
    end

    travel_to Time.zone.local(2026, 6, 16, 12) do
      assert_predicate card.reload, :rewardable?
    end
  end

  test "a penalty on the birthday can leave the halved requirement unchanged" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card

    travel_to Time.zone.local(2026, 6, 15, 12) do
      5.times { card.stickers.create!(kind: :positive) }
      card.stickers.create!(kind: :negative)

      assert_equal 5, card.required_stickers
    end
  end

  test "progress label matches the required stickers after midnight" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card

    travel_to Time.zone.local(2026, 6, 15, 12) do
      5.times { card.stickers.create!(kind: :positive) }
    end

    travel_to Time.zone.local(2026, 6, 16, 12) do
      assert_equal card.required_stickers.to_s, card.reload.progress_total_label
    end
  end

  test "progress label shows the halved total on the birthday" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card
    2.times { card.stickers.create!(kind: :negative) }

    travel_to Time.zone.local(2026, 6, 15, 12) do
      assert_equal "6", card.progress_total_label
    end
  end

  test "progress label keeps the plain forms on a normal day" do
    child = create_child(goal: 10)
    card = child.active_sticker_card

    assert_equal "10", card.progress_total_label

    card.stickers.create!(kind: :negative)

    assert_equal "10+1", card.reload.progress_total_label
  end

  test "progress label runs a single query" do
    child = create_child(goal: 10, birthdate: Date.new(2015, 6, 15))
    card = child.active_sticker_card
    card.stickers.create!(kind: :negative)
    card = child.sticker_cards.find(card.id)
    card.child_profile

    assert_queries_count(1) { ActiveRecord::Base.uncached { card.progress_total_label } }
  end

  private

  def create_child(goal:, birthdate: nil)
    user = User.create!(name: "Test Child", email: "test_child_#{SecureRandom.hex(4)}@example.com",
password: "password", role: :child)
    user.child_profile.tap { |p| p.update!(sticker_goal: goal, birthdate: birthdate) }
  end

  def dom_id(...)
    ActionView::RecordIdentifier.dom_id(...)
  end

  def stream_targets(streams)
    streams.map { |stream| stream["target"] }
  end
end
