require "test_helper"

class BirthdayGoalTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(name: "Birthday Kid", email: "bday_#{SecureRandom.hex(4)}@example.com",
      password: "password", role: :child)
    @profile = @user.child_profile
    @profile.update!(sticker_goal: 10, birthdate: Date.new(2018, 6, 15))
  end

  test "a birthday sticker completes the card and creates the next one" do
    @profile.update!(birthdate: Date.current.prev_year(8))
    card = @profile.active_sticker_card

    # No travel_to here: a frozen clock gives the touch and the completion stamp one updated_at,
    # so the card never saves a change and the next card is not created.
    5.times { card.stickers.create!(kind: :positive) }

    assert_equal 2, @profile.sticker_cards.count
    travel_to Time.zone.now + 1.day do
      assert_equal card, @profile.reload.rewardable_sticker_card
    end
  end

  test "the child dashboard shows the halved card on the birthday" do
    card = @profile.active_sticker_card
    2.times { card.stickers.create!(kind: :negative) }
    4.times { card.stickers.create!(kind: :positive) }
    sign_in_as @user

    travel_to Time.zone.local(2026, 6, 15, 10) do
      get child_dashboard_path
    end

    assert_response :success
    assert_select "p", text: "4/6"
    assert_select "progress[max=?]", "6"
    assert_select "ul.stickers li.negative", count: 2
    assert_select "ul.stickers li.empty", count: 2
  end

  test "the child dashboard keeps penalties as slots on a normal day" do
    card = @profile.active_sticker_card
    2.times { card.stickers.create!(kind: :negative) }
    4.times { card.stickers.create!(kind: :positive) }
    sign_in_as @user

    travel_to Time.zone.local(2026, 6, 16, 10) do
      get child_dashboard_path
    end

    assert_select "p", text: "4/10+2"
    assert_select "ul.stickers li.empty", count: 6
  end
end
