# Task runner entrypoint.
#
# Tasks here wrap `bundle exec cucumber` (or `parallel_cucumber`) with the
# right ENVIRONMENT and Cucumber profile. Run `bundle exec rake -T` to list.
#
# Rake's built-in convention is that KEY=value pairs after the task name
# become ENV vars, e.g.:
#
#   bundle exec rake run:ci ENVIRONMENT=demo TAGS=@smoke

require 'rake'
require 'fileutils'

DEFAULT_ENVIRONMENT = 'test'.freeze
RERUN_DIR    = 'rerun_output'.freeze
ALLURE_DIR   = 'output/allure-results'.freeze
MERGED_RERUN = File.join(RERUN_DIR, 'failed_scenarios.txt').freeze

# ---------------------------------------------------------------------------
# Public tasks
# ---------------------------------------------------------------------------

namespace :run do
  desc 'Run full suite against the TEST environment'
  task :test do
    run_cucumber(environment: 'test')
  end

  desc 'Run full suite against the DEMO environment'
  task :demo do
    run_cucumber(environment: 'demo')
  end

  desc 'Run @smoke tests (override env with ENVIRONMENT=demo)'
  task :smoke do
    run_cucumber(environment: env_or_default, tags: '@smoke')
  end

  desc 'Run with CI profile: pretty + Allure + rerun (single process)'
  task :ci do
    prepare_output_dirs
    run_cucumber(environment: env_or_default, profile: 'ci', tags: ENV['TAGS'])
  end

  desc 'Run in parallel: THREADS=N (default 2). Uses parallel_cucumber + Allure.'
  task :parallel do
    prepare_output_dirs
    run_parallel(
      environment: env_or_default,
      threads:     Integer(ENV.fetch('THREADS', '2')),
      tags:        ENV['TAGS']
    )
  end

  desc 'Re-run scenarios listed in rerun_output/failed_scenarios.txt'
  task :rerun do
    unless File.exist?(MERGED_RERUN) && !File.zero?(MERGED_RERUN)
      abort "No failures to re-run: #{MERGED_RERUN} is missing or empty."
    end
    prepare_output_dirs(clean_rerun: false)
    run_cucumber(
      environment: env_or_default,
      profile:     'ci',
      extra:       [MERGED_RERUN]
    )
  end

  desc 'Run a single feature file (FEATURE=path/to.feature)'
  task :feature do
    feature = ENV.fetch('FEATURE') { abort 'Set FEATURE=features/<name>.feature' }
    run_cucumber(environment: env_or_default, extra: [feature])
  end
end

namespace :rerun do
  desc 'Merge per-worker rerun files into one failed_scenarios.txt'
  task :merge do
    files = Dir.glob(File.join(RERUN_DIR, 'parallel_*.txt'))
    if files.empty?
      puts "No parallel_*.txt files in #{RERUN_DIR}."
      next
    end
    File.open(MERGED_RERUN, 'w') do |out|
      files.sort.each do |path|
        content = File.read(path).strip
        out.puts(content) unless content.empty?
      end
    end
    puts "→ Merged #{files.size} files into #{MERGED_RERUN}"
    puts File.read(MERGED_RERUN)
  end
end

namespace :allure do
  desc 'Open the locally generated Allure report (requires allure CLI on PATH)'
  task :open do
    sh 'allure serve output/allure-results'
  end

  desc 'Generate a static Allure HTML report into allure-report/'
  task :report do
    sh 'allure generate output/allure-results --clean -o allure-report'
  end
end

# Top-level shortcuts.
desc 'Alias for run:test'
task test: 'run:test'
desc 'Alias for run:demo'
task demo: 'run:demo'
desc 'Alias for run:smoke'
task smoke: 'run:smoke'
desc 'Alias for run:parallel'
task parallel: 'run:parallel'

task default: 'run:test'

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def run_cucumber(environment:, tags: nil, profile: nil, extra: [])
  ENV['ENVIRONMENT'] = environment
  cmd  = %w[bundle exec cucumber]
  cmd += ['-p', profile] if profile
  cmd += ['--tags', tags] if tags && !tags.empty?
  cmd += Array(extra)
  puts "→ ENVIRONMENT=#{environment}  #{cmd.join(' ')}"
  sh(*cmd)
end

def run_parallel(environment:, threads:, tags: nil)
  ENV['ENVIRONMENT'] = environment
  cucumber_args = ['-p', 'parallel']
  cucumber_args += ['--tags', tags] if tags && !tags.empty?
  cmd = ['bundle', 'exec', 'parallel_cucumber',
         '-n', threads.to_s,
         '-o', cucumber_args.join(' ')]
  puts "→ ENVIRONMENT=#{environment}  THREADS=#{threads}  #{cmd.join(' ')}"
  sh(*cmd)
end

def env_or_default
  ENV.fetch('ENVIRONMENT', DEFAULT_ENVIRONMENT)
end

def prepare_output_dirs(clean_rerun: true)
  FileUtils.mkdir_p(RERUN_DIR)
  FileUtils.mkdir_p(ALLURE_DIR)
  if clean_rerun
    Dir.glob(File.join(RERUN_DIR, 'parallel_*.txt')).each { |f| File.delete(f) }
    File.delete(MERGED_RERUN) if File.exist?(MERGED_RERUN)
  end
end
