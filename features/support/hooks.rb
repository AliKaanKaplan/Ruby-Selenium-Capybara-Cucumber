Before do |scenario|
  @scenario_name = scenario.name
end

After do |scenario|
  if scenario.failed?
    timestamp  = Time.now.strftime('%Y%m%d-%H%M%S')
    safe_name  = scenario.name.gsub(/[^0-9A-Za-z._-]/, '_')[0, 80]
    filename   = "#{timestamp}_#{safe_name}.png"
    screenshot = File.join(Capybara.save_path, filename)
    page.save_screenshot(screenshot)
    embed(screenshot, 'image/png', "Screenshot: #{filename}") if respond_to?(:embed)
  end
  Capybara.reset_sessions!
end
