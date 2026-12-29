require "test_helper"

class BirthdayGoalTest < ActionDispatch::IntegrationTest
  test "a birthday sticker completes the card and creates the next one" do
    user = User.create!(name: "Birthday Kid", email: "bday_#{SecureRandom.hex(4)}@example.com",
      password: "password", role: :child)
    profile = user.child_profile
    profile.update!(sticker_goal: 10, birthdate: Date.current.prev_year(8))
    card = profile.active_sticker_card

    5.times { card.stickers.create!(kind: :positive) }

    assert_equal 2, profile.sticker_cards.count
    travel_to Time.zone.now + 1.day do
      assert_equal card, profile.reload.rewardable_sticker_card
    end
  end
end
