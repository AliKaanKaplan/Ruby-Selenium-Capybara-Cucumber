require 'capybara'
require 'selenium-webdriver'

module BrowserHelper
  WINDOW_SIZE = '1920,1080'.freeze

  module_function

  def register_drivers
    register_chrome
    register_headless_chrome
    register_firefox
    register_headless_firefox
  end

  def register_chrome
    Capybara.register_driver(:chrome) do |app|
      Capybara::Selenium::Driver.new(app, browser: :chrome, options: chrome_options)
    end
  end

  def register_headless_chrome
    Capybara.register_driver(:headless_chrome) do |app|
      options = chrome_options
      options.add_argument('--headless=new')
      options.add_argument('--disable-gpu')
      options.add_argument('--no-sandbox')
      Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
    end
  end

  def register_firefox
    Capybara.register_driver(:firefox) do |app|
      Capybara::Selenium::Driver.new(app, browser: :firefox, options: firefox_options)
    end
  end

  def register_headless_firefox
    Capybara.register_driver(:headless_firefox) do |app|
      options = firefox_options
      options.add_argument('-headless')
      Capybara::Selenium::Driver.new(app, browser: :firefox, options: options)
    end
  end

  def chrome_options
    options = Selenium::WebDriver::Chrome::Options.new
    options.add_argument("--window-size=#{WINDOW_SIZE}")
    options
  end

  def firefox_options
    options = Selenium::WebDriver::Firefox::Options.new
    width, height = WINDOW_SIZE.split(',')
    options.add_argument("--width=#{width}")
    options.add_argument("--height=#{height}")
    options
  end
end
