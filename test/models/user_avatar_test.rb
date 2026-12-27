require "test_helper"

class UserAvatarTest < ActiveSupport::TestCase
  test "user is invalid with a spoofed image content type" do
    user = users(:parent)
    user.avatar.attach(
      io: StringIO.new("not an image"),
      filename: "avatar.png",
      content_type: "image/png"
    )

    assert_not user.valid?
    assert_includes user.errors.details[:avatar].pluck(:error), :invalid_content_type
  end

  test "user is invalid with an oversized avatar" do
    user = users(:parent)
    user.avatar.attach(
      io: StringIO.new("x" * 6.megabytes),
      filename: "avatar.png",
      content_type: "image/png"
    )

    assert_not user.valid?
    assert_includes user.errors.details[:avatar].pluck(:error), :file_size_too_large
  end

  test "avatar displayable is true for a saved attached avatar" do
    user = users(:parent)
    File.open(file_fixture("avatar.png")) do |file|
      user.avatar.attach(io: file, filename: "avatar.png", content_type: "image/png")
      user.save!
    end

    assert_predicate user, :avatar_displayable?
  end

  test "avatar displayable is false for an attached avatar that was not saved" do
    user = users(:parent)
    user.avatar.attach(io: StringIO.new("not an image"), filename: "avatar.png", content_type: "image/png")

    assert_not user.save
    assert_predicate user.avatar, :attached?
    assert_not user.avatar_displayable?
  end

  test "avatar displayable is false without an avatar" do
    assert_not users(:parent).avatar_displayable?
  end
end
