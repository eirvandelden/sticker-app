require "application_system_test_case"

# The parent dashboard on an iPhone 12 mini home-screen app: 375 CSS px wide, and
# 728 CSS px tall once the status bar and the home indicator are taken off 812.
class ParentDashboardFitTest < ApplicationSystemTestCase
  IPHONE_12_MINI = { width: 375, height: 728, deviceScaleFactor: 3, mobile: true }.freeze

  # The full iPhone 12 mini screen with its real safe areas: the status bar on top
  # and the home indicator at the bottom.
  IPHONE_12_MINI_FULL_SCREEN = { width: 375, height: 812, deviceScaleFactor: 3, mobile: true }.freeze
  SAFE_AREA_INSETS = { top: 50, bottom: 34, left: 0, right: 0 }.freeze

  LONG_NAMES = {
    user: "Alexandra Wilhelmina van Dijke",
    user_two: "Bartholomeus Cornelis de Vries",
    user_three: "Charlotte Josephina Vermeulens"
  }.freeze

  setup do
    @emulated_sessions = []
  end

  teardown do
    @emulated_sessions.uniq.each do |name|
      Capybara.using_session(name) do
        page.driver.browser.page.command("Emulation.clearDeviceMetricsOverride")
        page.driver.browser.page.command("Emulation.setSafeAreaInsetsOverride", insets: {})
      end
    end
    Capybara.reset_sessions!
  end

  test "three children with no card ready fit above the tab bar on an iPhone 12 mini" do
    give_bob_a_fresh_card

    sign_in users(:parent)
    visit_on_iphone_12_mini parent_children_path

    children.each { |child| assert_dashboard_row child, mark_rewarded: false }
    assert_rows_fit_above_tab_bar
  end

  test "three children with a card ready each fit above the tab bar on an iPhone 12 mini" do
    children.each { |child| make_card_ready child }

    sign_in users(:parent)
    visit_on_iphone_12_mini parent_children_path

    children.each { |child| assert_dashboard_row child, mark_rewarded: true }
    assert_rows_fit_above_tab_bar
  end

  test "a row with only a card ready keeps the button and line style it had before allowances" do
    bob = child_profiles(:two)

    sign_in users(:parent)
    visit_on_iphone_12_mini parent_children_path

    style = page.evaluate_script(<<~JS)
      (() => {
        const row = document.getElementById("#{dom_id(bob, :dashboard_row)}");
        const css = (element, property) => getComputedStyle(element).getPropertyValue(property);
        const reward = row.querySelector('form[action="#{parent_child_reward_path(bob)}"] button');
        const footer = row.querySelector("footer button");
        const progressText = row.querySelector("progress + p, p:not([id])");
        const statusLine = document.getElementById("#{dom_id(bob, :reward_badge)}");
        return ["font-size", "padding-top", "padding-left", "line-height"].map((property) =>
          [property, css(reward, property), css(footer, property)]
        ).concat([["status line-height", css(statusLine, "line-height"), css(progressText, "line-height")]]);
      })()
    JS

    style.each { |property, actual, expected| assert_equal expected, actual, "Mark Rewarded row #{property}" }
  end

  test "long names and Dutch labels still fit above the tab bar" do
    LONG_NAMES.each { |fixture, name| users(fixture).update!(name: name) }
    children.each { |child| make_card_ready child }

    sign_in dutch_parent
    visit_on_iphone_12_mini parent_children_path

    children.each { |child| assert_dashboard_row child, mark_rewarded: true, locale: :nl }
    assert_rows_fit_above_tab_bar
  end

  test "three children with a card ready and both allowances owed fit above the tab bar in Dutch" do
    children.each do |child|
      make_card_ready child
      owe_both_allowances child
    end

    sign_in dutch_parent
    visit_on_iphone_12_mini parent_children_path

    children.each { |child| assert_owed_row child }
    assert_rows_fit_above_tab_bar
    assert_status_lines_not_cut_off
    assert_row_buttons_on_one_line
  end

  test "mark rewarded on the dashboard gives the card and removes the button" do
    charlie = child_profiles(:three)
    ready_card = make_card_ready charlie

    sign_in users(:parent)
    visit parent_children_path
    connect_turbo_cable_stream_sources

    within_dashboard_row(charlie) { click_button I18n.t("parent.actions.mark_rewarded") }

    within_dashboard_row(charlie) { assert_no_button I18n.t("parent.actions.mark_rewarded"), wait: 10 }
    assert_predicate ready_card.reload, :reward_given?
  end

  test "mark rewarded stays on the dashboard while a second card is ready" do
    charlie = child_profiles(:three)
    oldest_card = make_card_ready charlie
    newest_card = make_card_ready charlie

    sign_in users(:parent)
    visit parent_children_path
    connect_turbo_cable_stream_sources

    within_dashboard_row(charlie) { click_button I18n.t("parent.actions.mark_rewarded") }

    within_dashboard_row(charlie) do
      assert_selector "##{dom_id(charlie, :reward_badge)}",
                      text: I18n.t("parent.dashboard.rewardable_cards", count: 1), wait: 10
      assert_button I18n.t("parent.actions.mark_rewarded")
    end
    assert_predicate oldest_card.reload, :reward_given?
    assert_not newest_card.reload.reward_given?
  end

  test "mark rewarded appears live when a card completes and the rows still fit" do
    bob = child_profiles(:two)
    give_bob_a_fresh_card

    sign_in users(:parent)
    visit_on_iphone_12_mini parent_children_path
    connect_turbo_cable_stream_sources

    within_dashboard_row(bob) { assert_no_button I18n.t("parent.actions.mark_rewarded") }

    make_card_ready bob

    within_dashboard_row(bob) { assert_button I18n.t("parent.actions.mark_rewarded"), wait: 10 }
    assert_rows_fit_above_tab_bar
  end

  test "tab bar tabs share one row inside the viewport for parent, admin and child" do
    { users(:parent) => parent_children_path,
      users(:admin) => parent_children_path,
      users(:user) => child_dashboard_path }.each do |user, path|
      sign_in user
      visit_on_iphone_12_mini path

      assert_beheer_hub if user.admin?

      assert_tabs_in_one_row_inside_viewport user
      Capybara.reset_session!
    end
  end

  test "the phone tab bar holds only the hubs for parent, admin and child" do
    { users(:parent) => [ parent_children_path, 3 ],
      users(:admin) => [ parent_children_path, 4 ],
      users(:user) => [ child_dashboard_path, 2 ] }.each do |user, (path, hubs)|
      sign_in user
      visit_on_iphone_12_mini path

      assert_selector "body > header > nav.rail > ul > li", count: hubs
      assert_selector "body > header > nav.rail ul ul", count: 0
      assert_no_selector "body > header > nav.rail + nav", visible: :visible
      Capybara.reset_session!
    end
  end

  test "tab bar clears the home indicator and three ready rows still fit on an iPhone 12 mini" do
    children.each { |child| make_card_ready child }

    sign_in users(:parent)
    visit_on_iphone_12_mini_with_safe_areas parent_children_path

    assert_tabs_above_home_indicator
    assert_rows_fit_above_tab_bar
  end

  private

  def visit_on_iphone_12_mini_with_safe_areas(path)
    page.driver.browser.page.command("Emulation.setDeviceMetricsOverride", **IPHONE_12_MINI_FULL_SCREEN)
    page.driver.browser.page.command("Emulation.setSafeAreaInsetsOverride", insets: SAFE_AREA_INSETS)
    @emulated_sessions << Capybara.session_name
    visit path
  end

  def assert_tabs_above_home_indicator
    home_indicator_top = IPHONE_12_MINI_FULL_SCREEN[:height] - SAFE_AREA_INSETS[:bottom]
    bottoms = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("body > header > nav.rail > ul > li > a"), (tab) => tab.getBoundingClientRect().bottom)
    JS

    assert_not_empty bottoms
    bottoms.each do |bottom|
      assert_operator bottom, :<=, home_indicator_top, "Expected every tab to end above the home indicator"
    end
  end

  def within_dashboard_row(child, &)
    within("##{dom_id(child, :dashboard_row)}", &)
  end

  def children
    child_profiles(:one, :two, :three)
  end

  def dutch_parent
    User.create!(name: "Dutch Parent", email: "dutch-parent@example.com", password: "password",
                 role: :parent, locale: "nl")
  end

  # Bob's fixtures leave a card ready to reward; give it, and start Bob on an empty card.
  def give_bob_a_fresh_card
    sticker_cards(:completed_unrewarded).update!(reward_given: true)
    child_profiles(:two).sticker_cards.create!
  end

  # Fills the active card when it is not complete yet, and returns the card that is ready.
  def make_card_ready(profile)
    card = profile.active_sticker_card
    (card.required_stickers - card.positive_count).times { card.stickers.create!(kind: :positive) }
    card
  end

  def owe_both_allowances(child)
    { zakgeld: 500, kleedgeld: 3000 }.each do |kind, cents|
      allowance = child.allowances.find_by(kind: kind) ||
                  child.allowances.create!(kind: kind, amount_cents: cents, frequency: :weekly, due_day: 5,
                                           next_due_on: Date.today + 7)
      allowance.allowance_periods.create!(due_on: Date.today - 3) if allowance.owed_periods.empty?
    end
    child.reload
  end

  def assert_owed_row(child)
    within_dashboard_row(child) do
      assert_button I18n.t("parent.actions.mark_rewarded", locale: :nl)
      child.allowances.each do |allowance|
        amount = ActionController::Base.helpers.number_to_currency(allowance.period_amount, locale: :nl)

        assert_button I18n.t("parent.actions.mark_allowance_given", amount: amount, locale: :nl)
      end
    end
  end

  def assert_status_lines_not_cut_off
    cut_off = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll('[id^="reward_badge_"]')).filter((line) => line.scrollWidth > line.clientWidth).length
    JS

    assert_equal 0, cut_off, "Expected no status line to be cut off"
  end

  def assert_row_buttons_on_one_line
    lines = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll('[id^="dashboard_progress_"] > div'), (wrapper) =>
        new Set(Array.from(wrapper.querySelectorAll("button"), (button) => Math.round(button.getBoundingClientRect().top))).size)
    JS

    assert_not_empty lines
    lines.each { |count| assert_equal 1, count, "Expected every button of a row on one line" }
  end

  def sign_in(user)
    visit session_transfer_path(user.transfer_id)
    # The transfer page auto-submits via a Stimulus controller; give it more time
    # than Capybara's default before asserting the landed page.
    assert_current_path(user.child? ? child_dashboard_path : parent_children_path, wait: 10)
  end

  def visit_on_iphone_12_mini(path)
    page.driver.browser.page.command("Emulation.setDeviceMetricsOverride", **IPHONE_12_MINI)
    @emulated_sessions << Capybara.session_name
    visit path
  end

  def assert_dashboard_row(child, mark_rewarded:, locale: :en)
    within_dashboard_row(child) do
      assert_selector "h2", text: User.find(child.user_id).name
      assert_selector "progress"
      assert_button I18n.t("parent.actions.give_sticker", locale: locale)
      assert_button I18n.t("parent.actions.give_penalty", locale: locale)
      assert_mark_rewarded_button(mark_rewarded, locale)
    end
  end

  def assert_mark_rewarded_button(present, locale)
    label = I18n.t("parent.actions.mark_rewarded", locale: locale)
    present ? assert_button(label) : assert_no_button(label)
  end

  def assert_rows_fit_above_tab_bar
    layout = page.evaluate_script(<<~JS)
      (() => {
        window.scrollTo(0, 0);
        const parts = document.querySelectorAll('article[data-controller="confetti"] :is(h2, progress, button)');
        return {
          scrollY: window.scrollY,
          tabBarTop: document.querySelector("body > header").getBoundingClientRect().top,
          lowestBottom: Math.max(...Array.from(parts, (part) => part.getBoundingClientRect().bottom))
        };
      })()
    JS

    assert_equal 0, layout["scrollY"]
    assert_operator layout["tabBarTop"], :<, IPHONE_12_MINI[:height], "Expected the tab bar at the bottom of the screen"
    assert_operator layout["lowestBottom"], :<=, layout["tabBarTop"],
                    "Expected every row part to end above the tab bar at scroll position 0"
  end

  def assert_beheer_hub
    within("body > header > nav.rail") { assert_link I18n.t("menu.hubs.admin") }
  end

  def assert_tabs_in_one_row_inside_viewport(user)
    tabs = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("body > header > nav.rail > ul > li"), (tab) => {
        const box = tab.querySelector("a, button").getBoundingClientRect();
        return { label: tab.textContent.trim(), top: box.top, bottom: box.bottom, left: box.left, right: box.right };
      })
    JS

    row_top = tabs.first&.fetch("top")

    assert_not_empty tabs, "Expected tabs in the tab bar for #{user.name}"
    tabs.each { |tab| assert_in_delta row_top, tab["top"], 1, "Expected one row of tabs: #{user.name} #{tab}" }
    tabs.each { |tab| assert_tab_inside_viewport tab, user }
  end

  def assert_tab_inside_viewport(tab, user)
    message = "Expected the whole tab inside the viewport: #{user.name} #{tab}"

    assert_operator tab["left"], :>=, 0, message
    assert_operator tab["right"], :<=, IPHONE_12_MINI[:width], message
    assert_operator tab["bottom"], :<=, IPHONE_12_MINI[:height], message
  end
end
