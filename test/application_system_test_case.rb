require "test_helper"
require "capybara/selenium/driver_specializations/chrome_driver"

# Capybara 3.40 ends every Chrome session reset by asking
# Chrome to clear storage for the origin "*", and newer
# Chrome refuses "*" as an invalid URL, erroring every
# test in teardown even when the test itself passed. The
# reset has already navigated to about:blank and cleared
# cookies by the time that call runs, so its failure is
# safe to swallow; any other invalid-argument error still
# raises.
module ChromeResetStorageFix
  private

  def execute_cdp(cmd, params = {})
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    raise unless cmd == "Storage.clearDataForOrigin"
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetStorageFix)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
end
