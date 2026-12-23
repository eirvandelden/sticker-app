require "test_helper"

class Parent::ChildrenIndexStickerQueryTest < ActionDispatch::IntegrationTest
  # Measured on main before the owed allowance joined the status line.
  BASELINE_STICKER_QUERIES = 27

  test "index counts each child's ready cards once" do
    sign_in_as users(:parent)

    queries = sticker_queries { get parent_children_path }

    assert_response :success
    assert_operator queries.count, :<=, BASELINE_STICKER_QUERIES, queries.join("\n")
  end

  private

  def sticker_queries(&block)
    queries = []
    subscriber = lambda do |_name, _start, _finish, _id, payload|
      queries << payload[:sql] if sticker_query?(payload)
    end

    ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record", &block)
    queries
  end

  def sticker_query?(payload)
    payload[:name] != "SCHEMA" && payload[:sql].match?(/\bFROM "stickers"/)
  end
end
