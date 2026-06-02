# Ruby + Capybara + Cucumber Test Framework

A maintainable BDD test automation framework for web UI testing. Architecture, conventions, and anti-patterns are documented in [CLAUDE.md](CLAUDE.md).

## Install

Requires Ruby (3.0+) and Bundler.

```bash
bundle install
```

Selenium 4.11+ ships with Selenium Manager, so Chrome/Firefox drivers are resolved automatically.

## Run tests

The preferred entrypoint is **Rake** — it works the same on PowerShell, bash, and CI without any per-shell env-var syntax. List available tasks with:

```bash
bundle exec rake -T
```

### Rake tasks

```bash
bundle exec rake                 # default: full suite, TEST environment
bundle exec rake test            # full suite, TEST environment
bundle exec rake demo            # full suite, DEMO environment
bundle exec rake smoke           # @smoke tests, TEST environment
bundle exec rake run:smoke ENVIRONMENT=demo   # @smoke tests, DEMO environment
bundle exec rake run:ci ENVIRONMENT=demo      # CI profile (HTML + JSON), DEMO
bundle exec rake run:feature FEATURE=features/login.feature
```

Every Rake task sets `ENVIRONMENT` for you and shells out to `bundle exec cucumber` with the right flags. The `config/environments.yml` block keyed by that name controls `base_url`, `browser`, and `headless`.

### Calling Cucumber directly

If you need a flag the Rake tasks don't expose:

```bash
bundle exec cucumber                              # default = TEST
bundle exec cucumber -p smoke                     # smoke profile from cucumber.yml
bundle exec cucumber features/login.feature:5     # single scenario by line
```

PowerShell env-var syntax when not using Rake:

```powershell
$env:ENVIRONMENT="demo"; bundle exec cucumber
$env:HEADLESS="true";    bundle exec cucumber
```

## Switching environments

`config/environments.yml` holds per-environment settings (`base_url`, `browser`, `headless`). The active environment is chosen via `ENVIRONMENT` (defaults to `test`). Any field can be overridden ad-hoc with `BASE_URL`, `BROWSER`, or `HEADLESS` env vars.

## Adding a new page object

1. Create `pages/<name>_page.rb` with a class extending `BasePage`.
2. Define selectors as constants at the top — prefer `data-testid` / `data-cy` / accessible labels.
3. Expose action methods (`load`, `submit_form`, `logged_in?`, etc.) — never expose raw Capybara nodes.
4. Require it in `features/support/env.rb` (or add an autoloader if the list grows).
5. Expose an accessor in `features/support/world.rb` so steps can call it.

## Adding a new feature file

1. Create `features/<name>.feature`.
2. Use tags (`@smoke`, `@regression`, `@wip`, etc.) — these drive `cucumber -p smoke` and CI filtering.
3. Add the matching step definitions under `features/step_definitions/<name>_steps.rb`. Step bodies must be thin — delegate to page objects.

## Adding test data

- Static fixtures go in `config/users.yml` (or sibling YAML files loaded via `ConfigLoader`).
- Secrets (real credentials) must come from environment variables, not the YAML — `ConfigLoader.user(:valid)` automatically prefers `VALID_USERNAME` / `VALID_PASSWORD` when set.
- Locally, `.env` is honoured if `dotenv` is installed (already in the `:development` group).

## Reports & screenshots

- HTML and JSON reports: written under `reports/` when using `-p ci`.
- Screenshots: captured automatically on scenario failure into `screenshots/<timestamp>_<scenario>.png` by the `After` hook in `features/support/hooks.rb`.

Both directories are git-tracked via `.gitkeep`; their contents are ignored.

## Avoiding hardcoding

Nothing app-specific lives in code:

- URLs → `config/environments.yml` (or `BASE_URL` env var)
- Browser/headless mode → `config/environments.yml` (or `BROWSER` / `HEADLESS`)
- Credentials → `config/users.yml` with env-var override
- Selectors → constants in page objects, never inside features or steps
- Driver options → `helpers/browser_helper.rb`

Touching any of these requires editing one place, not many.

## Extending for Jenkins / LambdaTest

**Jenkins** — see the sample pipeline in [CLAUDE.md](CLAUDE.md#jenkins-readiness). It runs `bundle install`, executes the `ci` Cucumber profile, and archives `reports/**` and `screenshots/**`.

**LambdaTest** (or any remote Selenium grid):

1. Add a new driver registration in `helpers/browser_helper.rb` using `Selenium::WebDriver::Remote::Capabilities` pointing at the LambdaTest hub URL, with `LT_USERNAME` / `LT_ACCESS_KEY` read from env vars.
2. Add a `lambdatest` environment block to `config/environments.yml` with `browser: lambdatest`.
3. Map the symbol in `ConfigLoader#driver` to the new driver name.
