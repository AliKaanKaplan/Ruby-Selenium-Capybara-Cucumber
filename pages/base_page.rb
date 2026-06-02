require 'capybara/dsl'

# Page objects intentionally do NOT mix in RSpec::Matchers — `RSpec::Matchers#all`
# would shadow `Capybara::Node::Finders#all` and break collection lookups.
# Matchers belong in step definitions; the Cucumber World provides them there.
class BasePage
  include Capybara::DSL

  def visit_path(path)
    visit(path)
    self
  end

  def click_element(locator)
    find(locator).click
    self
  end

  # Same as click_element, but dispatches the click through the JavaScript
  # engine instead of Selenium's native pointer event. Use when a native click
  # finds the element but the page's JS handler doesn't fire (common with
  # `<a href="#">` links in headless Chrome).
  def js_click(locator)
    page.execute_script('arguments[0].click()', find(locator).native)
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
