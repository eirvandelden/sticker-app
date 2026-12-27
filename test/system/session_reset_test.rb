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

  test "resetting the session with a dialog open still signs the visitor out" do
    sign_in_parent
    open_confirm_dialog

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

  def open_confirm_dialog
    page.execute_script("setTimeout(() => confirm('probe'), 0)")
    Selenium::WebDriver::Wait.new(ignore: Selenium::WebDriver::Error::NoSuchAlertError)
                             .until { page.driver.browser.switch_to.alert }
  end
end
