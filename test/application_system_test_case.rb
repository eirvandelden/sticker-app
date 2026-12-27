require "test_helper"

# A cold CI runner takes about twice as long as a warm one, which is long enough
# to outrun Capybara's default and flake the sessions/preferences/realtime tests.
Capybara.default_max_wait_time = 10

# Backport of teamcapybara/capybara#2868 for Capybara 3.40.0. Chrome 158 and later refuse
# the wildcard origin ("* is not a valid URL") that 3.40.0 passes to Storage.clearDataForOrigin
# at the end of every session reset. Delete once a Capybara release after 3.40.0 is bundled.
module ClearsChromeStorageWithoutWildcardOrigin
  #: () -> void
  def reset!
    return unless @browser

    switch_to_window(window_handles.first)
    window_handles.slice(1..).each { |window| close_window(window) }
    return super if chromedriver_version < 73

    clear_browser_data(blank_the_page)
  end

  private

  # Navigates to about:blank and returns the browser origin of the page it left.
  #: () -> String?
  def blank_the_page
    timer = Capybara::Helpers.timer(expire_in: 10)
    begin
      origin = current_origin
      clear_storage unless uniform_storage_clear?
      @browser.navigate.to("about:blank")
      wait_for_empty_page(timer)
    rescue *unhandled_alert_errors
      accept_unhandled_reset_alert
      retry
    end
    origin
  end

  #: (String?) -> void
  def clear_browser_data(origin)
    execute_cdp("Storage.clearDataForOrigin", origin: "*", storageTypes: storage_types_to_clear)
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    execute_cdp("Network.clearBrowserCookies")
    return unless origin && clear_all_storage?

    execute_cdp("Storage.clearDataForOrigin", origin: origin, storageTypes: "local_storage")
  end

  #: () -> String?
  def current_origin
    origin = Addressable::URI.parse(current_url)&.origin
    origin if origin&.start_with?("http")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ClearsChromeStorageWithoutWildcardOrigin)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  teardown { clear_phone_emulation }

  # Resizes the browser to a phone through the DevTools protocol.
  def emulate_phone(width:, height:)
    @phone_emulated_in = Capybara.session_name
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
                                    width: width, height: height, deviceScaleFactor: 3, mobile: true)
  end

  # Puts the browser back to its normal size.
  def clear_phone_emulation
    return unless @phone_emulated_in

    Capybara.using_session(@phone_emulated_in) do
      page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    end
    @phone_emulated_in = nil
  end
end
