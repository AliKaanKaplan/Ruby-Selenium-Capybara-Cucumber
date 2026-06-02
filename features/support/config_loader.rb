require 'yaml'

module ConfigLoader
  CONFIG_DIR = File.expand_path('../../../config', __dir__)
  DEFAULT_ENVIRONMENT = 'test'.freeze
  DEFAULT_WAIT_SECONDS = 10

  module_function

  def environment
    ENV.fetch('ENVIRONMENT', DEFAULT_ENVIRONMENT)
  end

  def env_config
    environments.fetch(environment) do
      raise "Unknown ENVIRONMENT '#{environment}'. Available: #{environments.keys.join(', ')}"
    end
  end

  def base_url
    ENV['BASE_URL'] || env_config.fetch('base_url')
  end

  def browser
    (ENV['BROWSER'] || env_config.fetch('browser')).to_sym
  end

  def headless?
    return true  if ENV['HEADLESS'] == 'true'
    return false if ENV['HEADLESS'] == 'false'
    env_config.fetch('headless', false)
  end

  def driver
    case browser
    when :chrome  then headless? ? :headless_chrome  : :chrome
    when :firefox then headless? ? :headless_firefox : :firefox
    else browser
    end
  end

  def default_wait
    Integer(ENV['DEFAULT_WAIT'] || DEFAULT_WAIT_SECONDS)
  end

  def user(role)
    data = users.fetch(role.to_s) do
      raise "Unknown user role '#{role}'. Available: #{users.keys.join(', ')}"
    end
    data.merge(
      'username' => ENV["#{role.to_s.upcase}_USERNAME"] || data['username'],
      'password' => ENV["#{role.to_s.upcase}_PASSWORD"] || data['password']
    )
  end

  def environments
    @environments ||= load_yaml('environments.yml')
  end

  def users
    @users ||= load_yaml('users.yml')
  end

  def load_yaml(filename)
    path = File.join(CONFIG_DIR, filename)
    YAML.safe_load(File.read(path), aliases: true)
  end
end
