# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Goal

Build a maintainable Ruby + Capybara + Cucumber BDD test automation framework for web UI testing.

The framework must be designed with QA Lead standards: clean architecture, reusable components, dynamic configuration, stable selectors, CI/CD readiness, reporting, and easy onboarding for new QA engineers.

## Tech Stack

- Ruby
- Capybara
- Cucumber BDD
- RSpec Expectations
- Selenium WebDriver (Selenium Manager handles drivers from Selenium 4.11+; add `webdrivers` gem only if pinned to older Selenium)
- YAML for test data and environment configuration
- Jenkins compatible execution

## Core Principles

1. Do not hardcode environment URLs, credentials, browser names, or test data.
2. Use dynamic configuration through environment variables and YAML config files.
3. Keep Gherkin scenarios business-readable.
4. Keep step definitions thin.
5. Put UI interactions inside Page Object classes.
6. Put reusable utilities inside helper modules.
7. Use stable selectors such as `data-testid`, `data-cy`, or accessible labels where possible.
8. Avoid brittle XPath unless there is no alternative.
9. Never use `sleep` unless explicitly justified.
10. Use Capybara's built-in waiting and explicit expectations.
11. Make the framework CI/CD friendly.
12. Add screenshots on failure.
13. Generate readable reports.
14. Keep code simple, clean, and understandable for a QA automation team.

## Expected Project Structure

```text
ruby-capybara-cucumber-framework/
├── features/
│   ├── login.feature
│   ├── step_definitions/
│   │   └── login_steps.rb
│   └── support/
│       ├── env.rb
│       ├── hooks.rb
│       ├── world.rb
│       └── config_loader.rb
├── pages/
│   ├── base_page.rb
│   └── login_page.rb
├── helpers/
│   └── browser_helper.rb
├── config/
│   ├── environments.yml
│   └── users.yml
├── reports/
├── screenshots/
├── Gemfile
├── cucumber.yml
├── README.md
└── .gitignore
```

## Implementation Conventions

### Gemfile

Required gems:

- `cucumber`
- `capybara`
- `selenium-webdriver`
- `rspec-expectations`
- `dotenv` (optional, useful for local secrets)

### Configuration

`config/environments.yml` defines per-environment settings:

```yaml
test:
  base_url: "https://example.com"
  browser: "chrome"
  headless: false

demo:
  base_url: "https://example.com"
  browser: "chrome"
  headless: true
```

The active environment is selected with the `ENVIRONMENT` variable (defaults to `test`):

```bash
ENVIRONMENT=test bundle exec cucumber
```

A `ConfigLoader` in `features/support/config_loader.rb` reads the YAML and exposes typed accessors. Step definitions and page objects must read config through it — never load YAML inline.

### Browser Management

Supported browsers:

- chrome
- firefox
- headless chrome

Browser is selected dynamically from config or environment variables. Driver registration lives in `features/support/env.rb` via `Capybara.register_driver` — switch drivers per profile via `cucumber.yml`, not by editing code.

### Page Object Model

`BasePage` exposes reusable methods such as:

```ruby
visit_path(path)
click_element(locator)
fill_field(locator, value)
element_visible?(locator)
wait_for_text(text)
```

Concrete pages (e.g. `LoginPage`) extend or compose `BasePage`. Steps call page object methods — never raw Capybara nodes — so selectors stay out of `.feature` files and step definitions.

### Cucumber

Sample feature shape:

```gherkin
Feature: Login

  @smoke @login
  Scenario: User logs in successfully
    Given the user is on the login page
    When the user logs in with valid credentials
    Then the user should see the dashboard
```

Step definitions stay thin: they call page objects. Raw Capybara calls inside steps are only acceptable for trivial generic steps.

### Test Data

Credentials and test data come from `config/users.yml` or environment variables, read via `ConfigLoader`. Never hardcode credentials in steps, pages, or features.

### Hooks

`features/support/hooks.rb` handles:

- before scenario setup
- after scenario cleanup
- screenshot capture on failure (saved to `screenshots/`)
- browser reset / session cleanup

Capybara's built-in waiting matchers (`have_content`, `have_selector`) handle synchronization — do not use `sleep` or manual retry loops.

### Reporting

Formatters wired per profile in `cucumber.yml`:

- `default` — pretty (console only)
- `ci` — pretty + Allure (`output/allure-results/`) + rerun file
- `parallel` — same as `ci`, plus per-worker rerun files via `TEST_ENV_NUMBER`

Allure results are picked up by the Jenkins Allure plugin (or `bundle exec rake allure:open` locally if the Allure CLI is installed).

### Parallel execution

`parallel_tests` gem ships the `parallel_cucumber` binary. Workers are independent — each gets its own browser. Rule of thumb: only parallelize if the suite runs longer than ~5 min and tests don't share state. Trigger with `bundle exec rake run:parallel THREADS=4`.

### Rerun (failed-only re-execution)

Each worker writes its failed scenarios to `rerun_output/parallel_<n>.txt`. `bundle exec rake rerun:merge` consolidates them into `rerun_output/failed_scenarios.txt`. A subsequent `bundle exec rake run:rerun` runs only that subset — used for flaky-test stabilization and for Jenkins "rerun failed" build mode.

## Task Runner

`Rake` is the standard entrypoint. Tasks live in `Rakefile` and route to `bundle exec cucumber` with the correct flags and `ENVIRONMENT` value. This is the Ruby equivalent of npm scripts:

| Cypress / npm                  | Ruby / Rake                                   |
|--------------------------------|-----------------------------------------------|
| `npm run test:test`            | `bundle exec rake test`                       |
| `npm run test:demo`            | `bundle exec rake demo`                       |
| `npm run test:smoke`           | `bundle exec rake smoke`                      |
| `npm run` (list)               | `bundle exec rake -T`                         |

New environments are added by:

1. Adding a block in `config/environments.yml` (e.g. `staging:`).
2. Optionally adding a top-level task alias in `Rakefile` (`task staging: 'run:staging'`) and a `run:staging` task.

CI calls Rake — never raw `cucumber` — so the pipeline stays portable across shells.

## Common Commands

```powershell
bundle install

# Default = full suite against TEST
bundle exec rake

# Switch environments
bundle exec rake test
bundle exec rake demo

# Tag-filtered
bundle exec rake smoke
bundle exec rake run:smoke ENVIRONMENT=demo

# CI profile (Allure + rerun, single process)
bundle exec rake run:ci ENVIRONMENT=demo TAGS=@smoke

# Parallel execution
bundle exec rake run:parallel THREADS=4 ENVIRONMENT=demo TAGS=@smoke

# Rerun only the failures from the last run
bundle exec rake rerun:merge        # consolidate per-worker rerun files
bundle exec rake run:rerun          # re-execute failed scenarios

# Single feature
bundle exec rake run:feature FEATURE=features/login.feature

# Local Allure viewer (requires `allure` CLI on PATH)
bundle exec rake allure:open

# Raw cucumber for one-off needs
bundle exec cucumber features/login.feature:7
bundle exec cucumber --tags "@smoke and not @wip"
```

## Jenkins Readiness

The actual pipeline lives in [`Jenkinsfile`](Jenkinsfile) at the repo root and is structured as:

1. **Parameters** — `Environment`, `Browser`, `Headless`, `TagName`, `ThreadCount`, `Retry`, `RerunFailedOnly`, `SlackChannel`, `BRANCH_TAG`.
2. **Notify start** — Slack info message (skipped if `SlackChannel` is empty).
3. **Checkout** — checks out the branch picked via `BRANCH_TAG`.
4. **Install dependencies** — `bundle install` into `vendor/bundle`.
5. **Run tests** — either `rake run:parallel` (fresh run) or `rake run:rerun` (replay), driven by `RerunFailedOnly`.
6. **Post-run merge** — consolidates per-worker rerun files for the next replay build.
7. **Allure publish** — Allure plugin reads `output/allure-results`.
8. **Slack notify** — success / failure / aborted, each with totals parsed from the Allure history JSON.

Pipeline parameters flow into the Rake tasks as environment variables (`ENVIRONMENT`, `BROWSER`, `HEADLESS`, `THREADS`, `TAGS`). `ConfigLoader` reads them — feature files, page objects, and step definitions are unaware of the CI layer.

Adding a new environment: add a block in `config/environments.yml` and an entry to the `Environment` choice list in `Jenkinsfile`. No Rake change required.

Agent assumption: Linux/macOS (shell steps use `sh`). For a Windows agent, replace each `sh '…'` with `bat '…'` and switch env-var prefixes accordingly.

## Coding Style

- Use meaningful class and method names.
- Prefer readable code over clever code.
- Keep methods small.
- Avoid duplication.
- Add comments only where the logic is not obvious.
- Use `snake_case` for Ruby methods and variables.
- Use `PascalCase` for Ruby classes.
- Keep files focused on a single responsibility.

## README Coverage

The project README must explain:

- How to install Ruby dependencies.
- How to run all tests.
- How to run smoke tests.
- How to switch environments.
- How to add a new page object.
- How to add a new feature file.
- How to add test data.
- How screenshots and reports are generated.
- How this framework avoids hardcoding.
- How this framework can be extended for LambdaTest or Jenkins.

## Anti-Patterns to Avoid

- Single-file frameworks with all logic in one place.
- Business logic inside step definitions.
- Hardcoded URLs, users, passwords, or browser names.
- Fixed `sleep` calls.
- Fragile absolute XPath locators.
- Ignoring failure screenshots.
- Skipping README documentation.
- Over-engineering with unnecessary abstractions.
