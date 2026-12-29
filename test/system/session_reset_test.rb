require "application_system_test_case"

# Proves a session reset keeps system tests isolated from each other.
class SessionResetTest < ApplicationSystemTestCase
  test "resetting the session clears cookies and local storage" do
    sign_in_parent
    page.execute_script("localStorage.setItem('probe', '1')")

    page.driver.reset!

    visit account_path

    assert_current_path new_session_path
    assert_nil page.evaluate_script("localStorage.getItem('probe')")
  end

  test "resetting the session after a dialog was answered still signs the visitor out" do
    sign_in_parent
    answer_confirm_dialog

    page.driver.reset!

    visit account_path

    assert_current_path new_session_path
  end

  private

  def sign_in_parent
    visit new_session_path
    fill_in "Email", with: users(:parent).email
    fill_in "Password", with: "password"
    click_button "Sign in"

    assert_current_path parent_children_path
  end

  # Cuprite answers a dialog nobody handles by itself, so none stays open at reset. Handle this one
  # explicitly: it opens, the test accepts it, and the reset follows.
  def answer_confirm_dialog
    accept_confirm("probe") { page.execute_script("setTimeout(() => confirm('probe'), 0)") }
  end
end
