require 'capybara/dsl'
require 'rspec/expectations'

class BasePage
  include Capybara::DSL
  include RSpec::Matchers

  def visit_path(path)
    visit(path)
    self
  end

  def click_element(locator)
    find(locator).click
    self
  end

  def fill_field(locator, value)
    find(locator).set(value)
    self
  end

  def element_visible?(locator)
    has_selector?(locator, wait: ConfigLoader.default_wait)
  end

  def wait_for_text(text)
    has_text?(text, wait: ConfigLoader.default_wait)
  end
end
