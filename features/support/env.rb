require 'capybara/cucumber'
require 'rspec/expectations'
require 'fileutils'

project_root = File.expand_path('../../..', __dir__)
$LOAD_PATH.unshift(project_root) unless $LOAD_PATH.include?(project_root)

begin
  require 'dotenv/load'
rescue LoadError
  # dotenv is optional; ignore if not installed (e.g. on CI without dev gems)
end

# Allure is optional — only loaded when the gem is present (CI runs install it,
# local dev can skip). Results dir is also created so the formatter never errors
# out on a fresh clone.
allure_results_dir = File.join(project_root, 'output', 'allure-results')
FileUtils.mkdir_p(allure_results_dir)
FileUtils.mkdir_p(File.join(project_root, 'rerun_output'))

begin
  require 'allure-cucumber'
  AllureCucumber.configure do |c|
    c.results_directory       = allure_results_dir
    c.clean_results_directory = true
    c.logging_level           = Logger::WARN
  end
rescue LoadError
  # allure-cucumber not installed — pretty/rerun formatters still work.
end

require 'features/support/config_loader'
require 'helpers/browser_helper'
require 'pages/base_page'
require 'pages/login_page'
require 'pages/inventory_page'
require 'pages/cart_page'
require 'pages/checkout_info_page'
require 'pages/checkout_overview_page'
require 'pages/checkout_complete_page'

BrowserHelper.register_drivers

Capybara.default_driver         = ConfigLoader.driver
Capybara.javascript_driver      = ConfigLoader.driver
Capybara.app_host               = ConfigLoader.base_url
Capybara.default_max_wait_time  = ConfigLoader.default_wait
Capybara.save_path              = File.join(project_root, 'screenshots')
