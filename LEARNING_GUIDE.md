# Proje Rehberi — Ruby + Cucumber + Capybara

Bu dosya, projede yapılan her şeyi sıfırdan açıklar. Hedef: kodu okurken takılmamak, neyin neden orada olduğunu bilmek ve yeni özellik eklerken doğru yerden başlayabilmek.

---

## İçindekiler

1. [Genel bakış](#1-genel-bakış)
2. [Ruby temelleri (bu projede kullanılan)](#2-ruby-temelleri-bu-projede-kullanılan)
3. [Bundler ve Gemfile](#3-bundler-ve-gemfile)
4. [Cucumber](#4-cucumber)
5. [Capybara](#5-capybara)
6. [Selenium WebDriver](#6-selenium-webdriver)
7. [RSpec Expectations](#7-rspec-expectations)
8. [Page Object Model (POM)](#8-page-object-model-pom)
9. [Bizim mimari kararlarımız](#9-bizim-mimari-kararlarımız)
10. [Environment yönetimi](#10-environment-yönetimi)
11. [Rake — task runner](#11-rake--task-runner)
12. [Parallel testing](#12-parallel-testing)
13. [Rerun mekanizması](#13-rerun-mekanizması)
14. [Allure raporlama](#14-allure-raporlama)
15. [Jenkins Pipeline](#15-jenkins-pipeline)
16. [Tasarım prensipleri](#16-tasarım-prensipleri)
17. [Dosya dosya proje turu](#17-dosya-dosya-proje-turu)
18. [Gotchas ve sonraki adımlar](#18-gotchas-ve-sonraki-adımlar)

---

## 1. Genel bakış

**Ne yaptık:** [SauceDemo](https://www.saucedemo.com/) üzerinde Ruby ile yazılmış, Cucumber tarafından çalıştırılan, Capybara aracılığıyla Selenium kontrolündeki Chrome/Firefox'u süren bir UI test otomasyon framework'ü.

**Katman katman stack:**

```
Senaryolar (Gherkin)            ← features/*.feature
        ↓
Step definitions (Ruby)         ← features/step_definitions/*.rb
        ↓
Page Objects (Ruby class)       ← pages/*.rb
        ↓
Capybara DSL                    ← visit, find, click, fill_in
        ↓
Selenium WebDriver              ← browser otomasyonu
        ↓
Chrome / Firefox                ← gerçek tarayıcı
        ↓
https://www.saucedemo.com       ← test edilen uygulama
```

**Yardımcı sistemler:**

- `Rake` → task runner (npm scripts'in muadili)
- `Bundler` → dependency manager (npm/yarn'ın muadili)
- `parallel_tests` → birden fazla senaryoyu aynı anda koşmak
- `Allure` → görsel HTML rapor
- `Jenkins` → CI/CD pipeline'ı

---

## 2. Ruby temelleri (bu projede kullanılan)

### 2.1 Sınıf (Class) ve Modül (Module)

İkisi de "kod gruplaması" sağlar ama amaçları farklı.

**Class:** Instance oluşturulabilir. Inheritance var.

```ruby
class LoginPage < BasePage   # BasePage'den miras alıyor
  def load
    visit_path('/')
  end
end

page = LoginPage.new          # instance oluştur
page.load                     # method çağır
```

**Module:** Instance oluşturulamaz. Ya namespace olarak ya da başka sınıflara karıştırılarak (mixin) kullanılır.

```ruby
module ConfigLoader
  module_function   # bu modülün method'larını "modül seviyesi" yapar

  def environment
    ENV.fetch('ENVIRONMENT', 'test')
  end
end

ConfigLoader.environment    # → 'test'    instance gerek yok
```

**Bu projede class ne zaman, module ne zaman?**

| Tip | Örnek | Neden |
|---|---|---|
| `class` | `LoginPage`, `CartPage`, `BasePage` | Her sayfa için ayrı bir instance, kendi state'i (@username gibi) olabilir |
| `module` | `ConfigLoader`, `BrowserHelper`, `PageObjects` | State yok, sadece fonksiyon koleksiyonu — singleton mantığı |

### 2.2 `module_function` — Pratik singleton

```ruby
module ConfigLoader
  module_function

  def base_url
    'https://www.saucedemo.com'
  end
end

ConfigLoader.base_url   # modül üzerinden direkt çağrılabiliyor
```

`module_function` deklarasyonundan sonra tanımlanan tüm method'lar hem module üzerinden (`ConfigLoader.base_url`) hem de mixin yapılırsa instance üzerinden çağrılabilir. Pratikte global utility modülleri böyle yazılır.

### 2.3 Memoization — `@variable ||= ...`

```ruby
def environments
  @environments ||= load_yaml('environments.yml')
end
```

`||=` operatörü: "sol taraf `nil` ya da `false` ise sağ tarafı ata, değilse dokunma." Etkisi: YAML dosyası sadece **ilk çağrıda** okunur, sonraki çağrılarda cache'lenmiş `@environments` döner.

Bu pattern Cucumber gibi yüzlerce step'in aynı config'i okuduğu yerlerde disk I/O'yu öldürür.

### 2.4 Keyword arguments

```ruby
def login_as(username:, password:)
  fill_field(USERNAME_FIELD, username)
  fill_field(PASSWORD_FIELD, password)
  click_element(LOGIN_BUTTON)
end

login_page.login_as(username: 'standard_user', password: 'secret_sauce')
```

`username:` ve `password:` — adlandırılmış parametreler. Çağrı tarafında sıralama önemli değil ve okuyan kişi ne geçtiğini görüyor. Pozisyonel argümanlardan (`login_as('standard_user', 'secret_sauce')`) çok daha okunabilir.

### 2.5 Constant'lar

```ruby
class LoginPage < BasePage
  PATH           = '/'.freeze
  USERNAME_FIELD = '[data-test="username"]'.freeze
  PASSWORD_FIELD = '[data-test="password"]'.freeze
end
```

Büyük harfle başlayan isimler **constant** olarak yorumlanır. Selector'ları top-level sınıf alanında tutmak, "tek bir yerde değişsin" kuralının ifadesi.

`.freeze` — string'in immutable olması. Tipik bug: bir yerde `LOGIN_BUTTON << " extra"` yapılırsa tüm referanslar bozulur. Freeze bu kazayı engelliyor.

### 2.6 Symbol vs String

```ruby
:chrome           # symbol — küçük case, unique, immutable
'chrome'          # string — değiştirilebilir
```

Symbol'ler hash key'lerinde ve "enum" gibi sabit değerlerde kullanılır. String'ler kullanıcı-girişi ya da veri için.

```ruby
Capybara.default_driver = :chrome              # symbol
ENV['BROWSER'] = 'chrome'                      # string (ENV her zaman string)
```

`config_loader.rb`'da `to_sym` çağırmamızın sebebi: ENV'den string olarak gelen `"chrome"`'u Capybara'nın beklediği `:chrome` symbol'üne çevirmek.

### 2.7 `require` vs `require_relative`

```ruby
require 'capybara/cucumber'              # gem path'inden ara
require 'features/support/config_loader' # LOAD_PATH'ten ara
require_relative '../pages/base_page'    # şu dosyaya GÖRECELI path
```

Projede `require` kullandık çünkü `env.rb`'da load path'e proje kökünü ekledik:

```ruby
$LOAD_PATH.unshift(File.expand_path('../../..', __dir__))
```

Sonra her şeyi proje kökünden absolute path'le çağırıyoruz. Bu yöntem refactor'da daha dayanıklı (dosya taşınınca `../../../` saymak gerekmiyor).

### 2.8 Block syntax

```ruby
# do/end (multi-line için)
all(INVENTORY_ITEM).map do |item|
  item.find(ITEM_NAME).text
end

# {} (tek satır için)
all(INVENTORY_ITEM).map { |item| item.find(ITEM_NAME).text }
```

İkisi de aynı şey. Stil kuralı: tek satırsa `{}`, çok satırsa `do/end`.

### 2.9 Exception handling

```ruby
begin
  require 'allure-cucumber'
  AllureCucumber.configure { |c| ... }
rescue LoadError
  # gem yoksa sessizce devam
end
```

`begin/rescue/end` blok'u Java'daki `try/catch/finally`'nin Ruby muadili. Burada Allure gem'i yüklü değilse hata bastırılıyor — opsiyonel dependency pattern'i.

### 2.10 ENV ve ENV.fetch

```ruby
ENV['ENVIRONMENT']                              # nil dönebilir
ENV.fetch('ENVIRONMENT', 'test')                # yoksa default 'test'
ENV.fetch('FEATURE') { abort 'Set FEATURE=...' } # yoksa block çalışır
```

`fetch` default değer ister, programcı eksikliği unutmasın diye. `[]` sessizce nil dönebileceğinden bug üretir.

---

## 3. Bundler ve Gemfile

**Bundler nedir:** Ruby'nin dependency manager'ı. `npm` + `package.json` + `package-lock.json` üçlüsünün muadili:

| npm | Ruby |
|---|---|
| `package.json` | `Gemfile` |
| `package-lock.json` | `Gemfile.lock` |
| `npm install` | `bundle install` |
| `npx <cmd>` | `bundle exec <cmd>` |
| `node_modules/` | `vendor/bundle/` (lokal) ya da sistemde |

**Gemfile'ımız:**

```ruby
source 'https://rubygems.org'

gem 'cucumber', '~> 9.2'        # ~> 9.2 demek: >= 9.2 ve < 10.0
gem 'capybara', '~> 3.40'
gem 'selenium-webdriver', '~> 4.20'
gem 'rspec-expectations', '~> 3.13'
gem 'rake', '~> 13.2'
gem 'parallel_tests', '~> 4.7'
gem 'allure-cucumber', '~> 2.20'

group :development do
  gem 'dotenv', '~> 3.1'        # sadece local dev'de yüklü
end
```

**Version constraint:** `~> 9.2` — pessimistic version operator. "9.2'den büyük ama 10.0'a değmeyen tüm sürümler" anlamına gelir. 9.3, 9.5 olur ama 10.0 olmaz.

**`bundle exec` ne için:** Sistemde birden fazla Ruby versiyonu veya birden fazla cucumber sürümü olabilir. `bundle exec cucumber` Bundler'a "Gemfile.lock'taki tam sürümü kullan" der. Çıplak `cucumber` sistemdeki global sürümü çalıştırır — bu, "neden CI'da farklı sonuç alıyorum?" hatasının kaynağı.

---

## 4. Cucumber

### 4.1 Cucumber nedir?

BDD (Behavior-Driven Development) test runner. **Doğal dilde** yazılmış senaryoları **Ruby kodu** ile bağlar. İki katman:

1. **Feature dosyaları (`.feature`)** — Gherkin syntax'ında, business-readable
2. **Step definitions (`.rb`)** — Gherkin satırlarını Ruby method'larına bağlar

### 4.2 Gherkin syntax

```gherkin
Feature: Login                    # bir özellik
  As a SauceDemo user             # kullanıcı hikayesi (opsiyonel)
  I want to authenticate
  So that I can browse products

  Background:                     # her senaryodan önce çalışır
    Given the user is on the login page

  @smoke @login                   # tag'ler — filtreleme için
  Scenario: Standard user logs in successfully   # tek bir test
    When the user logs in as "standard_user"     # adım
    Then the products page should be displayed
```

**Anahtar kelimeler:**

| Keyword | Anlamı |
|---|---|
| `Feature:` | Bir özellik bloğu |
| `Scenario:` | Tek bir test senaryosu |
| `Background:` | Tüm senaryolardan önce çalışan ön-koşullar |
| `Given` | Başlangıç durumu ("verilen") |
| `When` | Eylem ("yapıldığında") |
| `Then` | Beklenti ("beklenir ki") |
| `And`, `But` | Önceki keyword'ün devamı |

### 4.3 Step definitions

```ruby
# features/step_definitions/login_steps.rb
When('the user logs in as {string}') do |role|
  credentials = ConfigLoader.user(role)
  login_page.login_as(
    username: credentials['username'],
    password: credentials['password']
  )
end
```

**`{string}` ve diğer Cucumber Expression parametreleri:**

| Pattern | Match |
|---|---|
| `{string}` | tırnaklı string: `"standard_user"` |
| `{int}` | tam sayı: `3` |
| `{float}` | ondalıklı sayı: `3.14` |
| `{word}` | tek kelime: `standard_user` |
| `{}` (boş) | her şey |

Cucumber 7+ "Cucumber Expressions" varsayılan. Eski projelerde regex pattern'leri (`/the user logs in as "([^"]+)"/`) görebilirsin.

### 4.4 Data table

```gherkin
When the user adds the following products to the cart:
  | Sauce Labs Backpack   |
  | Sauce Labs Bike Light |
```

```ruby
When('the user adds the following products to the cart:') do |table|
  table.raw.flatten.each { |product| inventory_page.add_to_cart(product) }
end
```

`table.raw` — tabloyu 2D Array'e çevirir. `flatten` — tek boyutlu hale getirir (tek sütun olduğu için).

Çoklu sütun için `table.hashes` çok kullanışlı:

```gherkin
When users are created:
  | name  | email           | role  |
  | Alice | alice@test.com  | admin |
  | Bob   | bob@test.com    | user  |
```

```ruby
table.hashes.each do |row|
  # row => { "name" => "Alice", "email" => "...", "role" => "admin" }
end
```

### 4.5 Hooks

```ruby
# features/support/hooks.rb
Before do |scenario|
  @scenario_name = scenario.name
end

After do |scenario|
  if scenario.failed?
    page.save_screenshot("screenshots/...")
  end
  Capybara.reset_sessions!
end
```

**Hook tipleri:**

- `Before` — her senaryodan **önce** çalışır
- `After` — her senaryodan **sonra** çalışır (başarılı/başarısız fark etmez)
- `BeforeAll` / `AfterAll` — tüm suite için bir kere
- `Around` — senaryoyu sarmalar

**Tag'le hook filtreleme:**

```ruby
Before('@mobile') do
  # sadece @mobile tag'li senaryolardan önce çalışır
end
```

### 4.6 Tag'ler

```gherkin
@smoke @login
Scenario: ...
```

```bash
bundle exec cucumber --tags @smoke                # sadece @smoke
bundle exec cucumber --tags "@smoke and not @wip" # smoke ama wip değil
bundle exec cucumber --tags "@login or @cart"     # login veya cart
```

Tag'ler hem senaryoya hem feature'a hem hook'a uygulanabilir.

### 4.7 World

```ruby
# features/support/world.rb
module PageObjects
  def login_page
    @login_page ||= LoginPage.new
  end
end

World(PageObjects)
```

**World**, Cucumber'ın her senaryoda yeni bir "context" oluşturduğu instance. `World(PageObjects)` çağrısı PageObjects modülünü bu context'e mixin yapar. Sonuçta tüm step'ler `login_page` method'una erişebilir.

Bu, klasik **dependency injection** pattern'i — step'ler page object'i import etmiyor, World tarafından sağlanıyor.

### 4.8 cucumber.yml profile'ları

```yaml
default: --format pretty --strict
smoke:   --tags @smoke --format pretty
ci: --format pretty --format AllureCucumber::CucumberFormatter --format rerun --out rerun_output/parallel_1.txt --strict
```

```bash
bundle exec cucumber                 # default profile
bundle exec cucumber -p smoke        # smoke profile
bundle exec cucumber -p ci           # ci profile
```

Profile = komut satırı argümanları için isim alias'ı. Çok parametre tekrarlanmasın diye.

**ERB ile dinamik profile:**

```yaml
<%
  worker = ENV['TEST_ENV_NUMBER'].to_s.empty? ? '1' : ENV['TEST_ENV_NUMBER']
%>
parallel: --format rerun --out rerun_output/parallel_<%= worker %>.txt
```

`<% ... %>` Ruby kodu çalıştırır, `<%= ... %>` çıktısını yazar. cucumber.yml'ı ERB template olarak işler — dinamik profile yapılabilir.

### 4.9 `--strict`

Cucumber pending (henüz yazılmamış) ya da undefined step'leri varsayılan olarak warning'le geçer. `--strict` bunları failure'a çevirir — CI'da "yazılmamış step var ama suite yeşil" durumu olmasın diye.

---

## 5. Capybara

### 5.1 Capybara nedir?

Browser otomasyonu için **DSL** (Domain-Specific Language) sağlayan bir gem. Selenium WebDriver'ın üzerine "insan dilinde browser komutları" katmanı kuruyor.

Capybara olmadan Selenium ile login:
```ruby
driver.find_element(:css, '#username').send_keys('standard_user')
driver.find_element(:css, '#password').send_keys('secret_sauce')
driver.find_element(:css, '#login-button').click
```

Capybara ile:
```ruby
fill_in 'username', with: 'standard_user'
fill_in 'password', with: 'secret_sauce'
click_button 'Login'
```

### 5.2 Capybara'nın temel method'ları

```ruby
visit('/login')                                  # sayfaya git
find('[data-test="username"]')                   # element bul
find('[data-test="username"]').set('value')      # input'a değer koy
click_button('Login')                            # buton tıkla
click_link('Sign Up')                            # link tıkla
fill_in('username', with: 'standard_user')       # input doldur
choose('Male')                                   # radio
check('I agree')                                 # checkbox
uncheck('Send me emails')
select('Chrome', from: 'browser')                # dropdown
attach_file('avatar', '/path/to/file.png')

has_content?('Welcome')                          # metin var mı?
has_text?('Products')                            # alternatif
has_css?('.alert')                               # CSS selector var mı?
has_no_content?('Error')                         # özellikle yokluk kontrolü

within('.modal') do                              # scope'u daralt
  click_button('Confirm')
end

page.save_screenshot('shot.png')                 # ekran görüntüsü
current_path                                     # URL path'i
current_url                                      # tam URL
```

### 5.3 Capybara'nın bekleme stratejisi

**En kritik konsept.** Capybara `find`, `has_content?`, `has_css?` gibi method'lar **otomatik olarak bekler** — element o anda yoksa `Capybara.default_max_wait_time` (varsayılan 2 saniye, biz 10'a çektik) süresince DOM'u tarar, bulamazsa hata fırlatır.

```ruby
# Bu otomatik bekler
find('[data-test="cart-badge"]')

# Bu da otomatik bekler — özellikle "var olmasını bekle" 
expect(page).to have_content('Welcome')

# YANLIŞ — sleep KULLANMA
sleep 5
find('[data-test="cart-badge"]')
```

**Negative match'lerde tuzak:**

```ruby
# YANLIŞ — bu YOK olduğunu beklemiyor, varsa false dönüyor
has_content?('Error') == false

# DOĞRU — bu yokluğu BEKLER (mesela element silinene kadar)
has_no_content?('Error')
```

`has_X?` ve `has_no_X?` ayrı method'lar çünkü ayrı bekleme stratejileri var.

### 5.4 Selector'lar

Capybara varsayılan CSS selector kullanır:

```ruby
find('.cart_item')                    # CSS class
find('#username')                     # CSS id
find('[data-test="username"]')        # attribute
find(:xpath, '//div[@id="x"]')        # explicit XPath
find(:link, 'Sign Up')                # link by text
find(:button, 'Login')                # button by text
```

**`data-test` neden tercih edilir:**

- `#username` — UI değişirse kırılır (id silinebilir, değişebilir)
- `.btn-primary` — stil class'ı, başka 50 yerde olabilir
- `[data-test="login-button"]` — sadece test için var, dev'in dokunmama sözü var

SauceDemo `data-test` attribute'larını her interaktif element'e koymuş, bu yüzden tüm seçiciler `data-test` üzerinden.

### 5.5 Driver registration

```ruby
# helpers/browser_helper.rb
Capybara.register_driver(:headless_chrome) do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument('--headless=new')
  options.add_argument('--window-size=1920,1080')
  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

Capybara.default_driver = :headless_chrome
```

**`register_driver`** — bir tarayıcı konfigürasyonunu isimle kaydeder. `default_driver` ile hangisinin kullanılacağı seçilir.

Birden fazla driver kaydetmek "çoklu environment'a hazırlık" — config'e göre runtime'da `chrome` mu yoksa `headless_chrome` mu kullanılacağına `ConfigLoader#driver` karar veriyor.

### 5.6 Session

Capybara'nın "session" kavramı = bir tarayıcı oturumu (cookies, local storage, vs.).

```ruby
Capybara.reset_sessions!     # tüm session'ları sıfırla (logout)
```

Her senaryodan sonra `After` hook'unda bunu çağırıyoruz — testler birbirinin state'inden etkilenmesin diye.

---

## 6. Selenium WebDriver

### 6.1 WebDriver protokolü

W3C standardı bir protokol. Test kodu HTTP üzerinden bir "driver server"a komut gönderir, driver tarayıcıyı sürer. Şematik:

```
test kodu  →  Selenium binding (Ruby)  →  HTTP  →  ChromeDriver  →  Chrome
```

### 6.2 Driver binary management

Eskiden ChromeDriver'ı manuel indirip PATH'e koymak gerekirdi. `webdrivers` gem'i bunu otomatize ediyordu. Selenium 4.11+ ise **Selenium Manager** ile bunu kendi yapıyor — ekstra gem gereksiz.

Bizim projede `webdrivers` koymadık çünkü `selenium-webdriver ~> 4.20` zaten Selenium Manager içeriyor.

### 6.3 Browser options

```ruby
options = Selenium::WebDriver::Chrome::Options.new
options.add_argument('--headless=new')        # yeni headless mode (Chrome 109+)
options.add_argument('--disable-gpu')
options.add_argument('--no-sandbox')          # Docker/CI'da gerekli
options.add_argument('--window-size=1920,1080')
```

Bunlar Chrome'un command-line flag'leri. Tüm liste: chromium docs.

### 6.4 Headless vs headful

**Headless:** Tarayıcının görsel arayüzü açılmaz, hızlı çalışır. CI için ideal.  
**Headful:** Gerçek tarayıcı açılır, görerek debug yapabilirsin.

`ConfigLoader#headless?` `ENV['HEADLESS']` veya YAML'daki değere bakıp doğru driver'ı seçiyor.

---

## 7. RSpec Expectations

### 7.1 Matcher'lar

```ruby
expect(actual).to eq(expected)         # eşit
expect(actual).to be(expected)         # SAME object (===)
expect(actual).to be_truthy            # nil/false değil
expect(actual).to be > 5
expect(actual).to include('text')
expect(array).to contain_exactly(1, 2, 3)
expect(string).to match(/regex/)
expect { code }.to raise_error(SomeError)

expect(actual).not_to be_empty         # negation
```

**`eq` vs `be`:**
- `eq` — değer eşitliği (`==`)
- `be` — referans eşitliği (`equal?` / `===`)

```ruby
expect("hello").to eq("hello")  # ✓
expect("hello").to be("hello")  # ✗ farklı object instance'ları
expect(true).to be(true)        # ✓ true singleton
```

### 7.2 Custom message

```ruby
expect(prices).to eq(prices.sort),
  "Fiyatlar artan sırada bekleniyordu, gelen: #{prices.inspect}"
```

Virgül sonrası mesaj = assertion fail olursa gösterilecek hata mesajı. Çok değerli — sadece "expected X got Y" yerine bağlam görüyorsun.

---

## 8. Page Object Model (POM)

### 8.1 Pattern nedir?

Her sayfa için bir Ruby sınıfı yaz. Sınıf:

- Selector'ları **constant** olarak içerir
- Sayfada yapılabilecek aksiyonları **method** olarak sunar
- Step definition'a Capybara'nın `find`, `click` gibi şeylerini sızdırmaz

**Avantajı:** Selector tek yerde. UI değişince 30 step file'ı değil, 1 page object'i güncellersin.

### 8.2 BasePage (taban sınıf)

```ruby
class BasePage
  include Capybara::DSL          # find, visit, click bu sayede
  include RSpec::Matchers        # expect bu sayede

  def visit_path(path)
    visit(path)
    self                         # method chaining için kendini döndür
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
```

`include Capybara::DSL` — Capybara'nın DSL method'larını BasePage'in instance'larına ekler. Yani `BasePage.new.visit('/login')` çalışır. Bu, Cucumber world'üyle aynı mantık.

### 8.3 Concrete page

```ruby
class LoginPage < BasePage           # BasePage'den miras
  PATH = '/'.freeze
  USERNAME_FIELD = '[data-test="username"]'.freeze
  PASSWORD_FIELD = '[data-test="password"]'.freeze
  LOGIN_BUTTON   = '[data-test="login-button"]'.freeze
  ERROR_MESSAGE  = '[data-test="error"]'.freeze

  def load
    visit_path(PATH)
  end

  def login_as(username:, password:)
    fill_field(USERNAME_FIELD, username)
    fill_field(PASSWORD_FIELD, password)
    click_element(LOGIN_BUTTON)
  end

  def error_visible?
    element_visible?(ERROR_MESSAGE)
  end

  def error_message
    find(ERROR_MESSAGE).text
  end
end
```

Step'ten kullanım:
```ruby
When('the user logs in as {string}') do |role|
  user = ConfigLoader.user(role)
  login_page.login_as(username: user['username'], password: user['password'])
end
```

Step Capybara'yı hiç görmüyor. UI değişirse sadece `LoginPage`'i güncellersin.

### 8.4 InventoryPage'deki ileri pattern

```ruby
def add_to_cart(product_name)
  click_element(add_button_for(product_name))
end

private

def add_button_for(product_name)
  "[data-test='add-to-cart-#{slug(product_name)}']"
end

def slug(product_name)
  product_name.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/^-|-$/, '')
end
```

`add_to_cart("Sauce Labs Backpack")` → slug `sauce-labs-backpack` → selector `[data-test='add-to-cart-sauce-labs-backpack']`.

Feature dosyasında "Sauce Labs Backpack" insanca yazılıyor, page object selector'u türetiyor. Veri tabanlı senaryolar için kritik.

`private` keyword'ü — `slug` ve `add_button_for` sadece sınıf içinden çağrılabilir, dışarıdan erişim yok. Encapsulation.

---

## 9. Bizim mimari kararlarımız

### 9.1 Klasör yapısı

```
features/
  *.feature                      # senaryolar
  step_definitions/              # senaryo → kod köprüsü
  support/                       # framework altyapısı (env, hooks, world, config_loader)
pages/                           # page objects
helpers/                         # browser kurulumu vs.
config/                          # YAML veri
```

`pages/` ve `helpers/` Cucumber'ın varsayılan otomatik yükleme klasörleri değil. Bu yüzden `env.rb`'a project root'u LOAD_PATH'e eklemek gerekti.

### 9.2 ConfigLoader pattern

Tek bir modül **tüm runtime konfigürasyonunu** yönetiyor: environment, browser, user, base_url, headless mode, wait süresi.

```ruby
ConfigLoader.environment    # → 'test'
ConfigLoader.base_url        # → 'https://www.saucedemo.com'
ConfigLoader.driver          # → :headless_chrome
ConfigLoader.user('standard_user')   # → { 'username' => ..., 'password' => ... }
```

**Hiçbir başka dosya YAML okumuyor, ENV değişkenine bakmıyor.** Tek nokta üzerinden erişim → değişiklik yapmak kolay, mock'lamak kolay.

**ENV override hierarchy:**

```
1. ENV (CI/Jenkins'ten gelir)        → en üst öncelik
2. config/*.yml (developer-friendly)
3. Hardcoded default ('test')
```

Bu, "convention over configuration" prensibinin pratik karşılığı.

### 9.3 BrowserHelper

```ruby
module BrowserHelper
  def self.register_drivers
    register_chrome
    register_headless_chrome
    register_firefox
    register_headless_firefox
  end
end
```

Driver kayıtları tek dosyada. Yeni bir driver (örn. LambdaTest remote) eklemek için sadece bu dosyaya method eklenir, başka hiçbir yer değişmez.

### 9.4 Hooks

```ruby
After do |scenario|
  if scenario.failed?
    page.save_screenshot(File.join(Capybara.save_path, filename))
    embed(screenshot, 'image/png', '...') if respond_to?(:embed)
  end
  Capybara.reset_sessions!
end
```

İki iş yapıyor:
1. **Başarısızlıkta screenshot** — debugging için
2. **Session reset** — bir sonraki senaryo temiz başlasın

`respond_to?(:embed)` — bazı Cucumber formatter'ları `embed` desteklemiyor; varsa rapora göm, yoksa atla. Defensive coding.

### 9.5 World ile dependency injection

```ruby
module PageObjects
  def login_page
    @login_page ||= LoginPage.new
  end
  # ... diğer page'ler
end

World(PageObjects)
```

- Her senaryoda yeni `@login_page` instance'ı (Cucumber world'ü her senaryo için yeniden oluşturur)
- Memoization sayesinde aynı senaryoda iki kere çağrı yapılsa tek instance kullanılır
- Step definition'lar `LoginPage.new` demek zorunda değil, sadece `login_page` der

---

## 10. Environment yönetimi

### 10.1 Üç katmanlı konfigürasyon

```
config/environments.yml      → versiyonlanan default'lar
       ↓ (override)
ENV vars                     → CI / lokal shell
       ↓ (override)
Komut satırı arg / Rake task → bu run'a özgü
```

### 10.2 YAML

```yaml
test:
  base_url: "https://www.saucedemo.com"
  browser: "chrome"
  headless: false

demo:
  base_url: "https://www.saucedemo.com"
  browser: "chrome"
  headless: true
```

YAML — "data serialization" formatı. JSON gibi ama insan-yazılabilir. Indent (2 space) önemli, tab kabul etmez.

### 10.3 Cypress muadili

| Cypress | Bizim proje |
|---|---|
| `cypress.config.js` | `config/environments.yml` |
| `process.env.CYPRESS_ENV` | `ENV['ENVIRONMENT']` |
| `cy.task('config')` | `ConfigLoader` modülü |
| `--env baseUrl=...` | `BASE_URL=... bundle exec ...` |

### 10.4 Yeni environment eklemek

3 dosya değişir:

1. `config/environments.yml` → yeni blok
2. `Rakefile` → opsiyonel alias task
3. `Jenkinsfile` → `Environment` choice'a yeni değer

Hiçbir page object, hiçbir step değişmez. Bu, **configuration over code** prensibinin işe yaramasının kanıtı.

---

## 11. Rake — task runner

### 11.1 Rake nedir?

Ruby'nin standart task runner'ı. `make` veya `npm scripts`'in muadili. Task'lar `Rakefile`'da tanımlanır.

```ruby
namespace :run do
  desc 'Run full suite against TEST environment'
  task :test do
    run_cucumber(environment: 'test')
  end
end

task default: 'run:test'   # `rake` yazınca bu çalışır
```

```bash
bundle exec rake -T          # task'ları listele
bundle exec rake run:test    # belirli task
bundle exec rake             # default
```

### 11.2 KEY=value konvansiyonu

Rake'in dahili özelliği: task adından sonraki `KEY=value` çiftleri ENV var'a yazılır.

```bash
bundle exec rake run:ci ENVIRONMENT=demo TAGS=@smoke
```

Bu komutta `ENV['ENVIRONMENT'] = 'demo'` ve `ENV['TAGS'] = '@smoke'` otomatik set edilir. Rake task da ENV'den okur:

```ruby
task :ci do
  run_cucumber(
    environment: ENV.fetch('ENVIRONMENT', 'test'),
    tags:        ENV['TAGS']
  )
end
```

### 11.3 `sh` ne yapıyor?

```ruby
sh('bundle', 'exec', 'cucumber', '-p', 'ci')
```

Rake'in shell-out method'u. Komutu çalıştırır, çıkış kodu sıfır değilse Rake task fail olur. CI'da kritik — sessiz hata olmasın.

### 11.4 namespace

```ruby
namespace :run do
  task :test do; end       # → 'run:test'
end

namespace :allure do
  task :open do; end       # → 'allure:open'
end
```

İki nokta üst üste ile gruplama. `rake -T` çıktısı düzenli olsun ve task adları çarpışmasın diye.

### 11.5 Task'lar arası bağımlılık

```ruby
task :report => :build_results do
  # build_results task'ı tamamlandıktan sonra çalışır
end
```

Bu projede direkt kullanmadık ama "test çalıştırmadan önce dependency yükle" gibi senaryolarda iş görür.

---

## 12. Parallel testing

### 12.1 `parallel_tests` gem'i

`parallel_tests` gem'i şu binary'leri kuruyor:

- `parallel_cucumber`
- `parallel_rspec`
- `parallel_test`

```bash
bundle exec parallel_cucumber -n 4 -o '-p parallel'
```

**Olan şey:** parallel_cucumber 4 ayrı Ruby process'i açıyor. Her process kendi `cucumber` instance'ını çalıştırıyor. Senaryolar `--group-by` stratejisine göre dağıtılıyor (default: dosya bazlı).

### 12.2 TEST_ENV_NUMBER

parallel_tests her worker process'e bir ENV var set ediyor: `TEST_ENV_NUMBER`.

- Worker 1: `TEST_ENV_NUMBER = ''` (boş string)
- Worker 2: `TEST_ENV_NUMBER = '2'`
- Worker 3: `TEST_ENV_NUMBER = '3'`

Bu sayede her worker farklı bir output dosyasına yazabilir (rerun, log, screenshot path), birbirini ezmez.

**Bizim cucumber.yml'da kullanımı:**

```yaml
<%
  worker = ENV['TEST_ENV_NUMBER'].to_s.empty? ? '1' : ENV['TEST_ENV_NUMBER']
%>
parallel: --format rerun --out rerun_output/parallel_<%= worker %>.txt
```

Worker 1 → `parallel_1.txt`, Worker 2 → `parallel_2.txt`, vs.

### 12.3 Ne zaman parallel?

**Evet:**
- Suite > 5 dakika
- Senaryolar bağımsız (shared DB, shared cache yok)
- Agent'ta yeterli RAM (her worker bir browser)

**Hayır:**
- Küçük suite (paralel overhead'i süreyi uzatır)
- Aynı kullanıcıyı kullanan testler (race condition)
- Test verisi paylaşımı var (delete-then-read gibi senaryolar bozulur)

### 12.4 SauceDemo özelinde dikkat

SauceDemo `standard_user` aynı anda 4 oturum açabiliyor mu? Evet — backend stateless. Ama gerçek bir e-ticaret sitesinde "aynı kullanıcı 2 sepete birden ekledi" çakışması yaşanabilir. Bu durumlarda paralel için kullanıcı havuzu oluşturulur.

---

## 13. Rerun mekanizması

### 13.1 Cucumber'ın rerun formatter'ı

```bash
bundle exec cucumber --format rerun --out rerun.txt
```

Çalışma bitince `rerun.txt` içeriği:
```
features/login.feature:8
features/checkout.feature:14
```

Bunlar **başarısız olan senaryoların** dosya:satır referansları.

### 13.2 Replay

```bash
bundle exec cucumber rerun.txt
```

Cucumber bu dosyayı okur, sadece içindeki senaryoları koşar.

### 13.3 Parallel + rerun

Her worker kendi rerun dosyasına yazar (`parallel_1.txt`, `parallel_2.txt`...). Replay yapmak için bunları tek dosyaya birleştirmek lazım:

```ruby
# Rakefile'da rerun:merge task'ı
files = Dir.glob('rerun_output/parallel_*.txt')
File.open('rerun_output/failed_scenarios.txt', 'w') do |out|
  files.sort.each { |path| out.puts(File.read(path)) }
end
```

### 13.4 Jenkins replay akışı

```
Build #42 (RerunFailedOnly=false)
   ↓
   Tüm suite koşar, 3 senaryo başarısız
   ↓
   rerun_output/failed_scenarios.txt arşivlenir
   ↓
   Developer fix atıyor
   ↓
Build #43 (RerunFailedOnly=true)
   ↓
   Sadece o 3 senaryo koşar
   ↓
   Hepsi geçer → yeşil
```

### 13.5 Flaky test stabilization

Bazı testler %5 ihtimalle network glitch yüzünden düşer. Pattern:

1. Suite koş
2. Düşen varsa `rake run:rerun` ile tekrar
3. İkinci sefer de düştüyse: gerçekten kırık
4. Geçtiyse: flaky, tag'leyip izlemeye al

`--retry N` flag'i bunun otomatize hali — Cucumber failed senaryoyu N kere otomatik tekrar dener.

---

## 14. Allure raporlama

### 14.1 Allure nedir?

Test sonuçlarını **görsel HTML rapora** dönüştüren bir framework. Java tabanlı CLI + dil-spesifik adapter'ları var (Ruby, Python, JS, Java...).

Rapor neler içerir:
- Senaryo bazlı sonuç (pass/fail/skip)
- Trend grafikleri (build by build)
- Screenshot'lar ve loglar
- Tag bazlı dağılım
- Süre analizi

### 14.2 allure-cucumber gem'i

```ruby
require 'allure-cucumber'

AllureCucumber.configure do |c|
  c.results_directory       = 'output/allure-results'
  c.clean_results_directory = true
end
```

Bu gem Cucumber'a **formatter** olarak takılır:

```yaml
ci: --format AllureCucumber::CucumberFormatter
```

Çalışma sırasında her senaryo için bir JSON dosyası `output/allure-results/`'a yazılır.

### 14.3 results vs report

- **Results** = ham veri (JSON dosyaları, screenshot'lar). `output/allure-results/`
- **Report** = HTML site. `allure generate` komutu results'tan üretir.

```bash
allure generate output/allure-results --clean -o allure-report
allure open allure-report
# veya doğrudan
allure serve output/allure-results
```

### 14.4 Jenkins entegrasyonu

Jenkins'in **Allure plugin'i** var. `allure([ results: [[path: 'output/allure-results']] ])` step'i:

1. Allure CLI'ı agent'a kuruyor
2. Results'tan HTML report üretiyor
3. Build sayfasına "Allure Report" linki ekliyor
4. History trend'i takip ediyor

History trend = build by build geçme oranı grafiği. `allure-report/history/history-trend.json` dosyasından `jq` ile parse edip Slack mesajına gömüyoruz.

---

## 15. Jenkins Pipeline

### 15.1 Declarative pipeline

```groovy
pipeline {
    agent any                  // hangi agent'ta koşacak
    parameters { ... }         // build başlatma formu
    environment { ... }        // tüm stage'lerde geçerli ENV var'lar
    stages {
        stage('A') { steps { ... } }
        stage('B') { steps { ... } }
    }
    post {                     // tüm pipeline bittikten sonra
        always { ... }
        success { ... }
        failure { ... }
        aborted { ... }
    }
}
```

### 15.2 Parameters — Jenkins UI formu

```groovy
parameters {
    string(name: 'TagName', defaultValue: '@smoke')
    choice(name: 'Environment', choices: ['test', 'demo'])
    booleanParam(name: 'Headless', defaultValue: true)
    gitParameter(name: 'BRANCH_TAG', type: 'PT_BRANCH')
}
```

Build başlatırken kullanıcı doldurur, kodda `params.TagName` ile erişilir.

**Avantaj:** Pipeline kodu hiç değişmiyor. Yeni environment seçimi = sadece form parametresi.

### 15.3 environment{} bloğu

```groovy
environment {
    ENVIRONMENT = "${params.Environment}"
    BROWSER     = "${params.Browser}"
    HEADLESS    = "${params.Headless}"
}
```

Bu bloktaki her şey shell komutlarına otomatik ENV var olarak aktarılır. ConfigLoader bunları okuyor.

### 15.4 sh vs bat

- `sh '...'` — Linux/Mac agent (bash)
- `bat '...'` — Windows agent (cmd)
- `powershell '...'` — Windows agent (PowerShell)

Bizim Jenkinsfile `sh` kullanıyor. Windows agent için `bat`'a çevrilmesi gerekir.

### 15.5 Multi-line shell command

```groovy
sh """
    ENVIRONMENT=${params.Environment} \
    BROWSER=${params.Browser} \
    THREADS=${params.ThreadCount} \
    bundle exec rake run:parallel
"""
```

`"""` Groovy'de triple-string. `${params.X}` Groovy interpolation. `\` shell satır birleştirme.

**Tehlike:** Groovy interpolation'ı Jenkins log'una param değerlerini yazıyor. Eğer parametre **secret** ise (token, password), bunun yerine `withCredentials` block kullan.

### 15.6 post actions

```groovy
post {
    always   { /* her durumda */ }
    success  { /* sadece pipeline yeşilse */ }
    failure  { /* sadece kırmızıysa */ }
    aborted  { /* manuel iptal edildi */ }
    unstable { /* test failure ama infra OK */ }
    cleanup  { /* en son, post'lardan sonra */ }
}
```

Bizim pipeline'da:
- `always` → Allure publish + history JSON parse
- `success` → yeşil Slack mesajı
- `failure` → kırmızı Slack mesajı + Allure linki
- `aborted` → gri Slack mesajı

### 15.7 archiveArtifacts

```groovy
archiveArtifacts(
    artifacts: 'rerun_output/**/*, screenshots/**/*',
    allowEmptyArchive: true
)
```

Belirtilen dosyaları Jenkins build'ine ekler. UI'da "Build Artifacts" altında indirilebilir oluyor. Replay build, önceki build'in arşivlenmiş `failed_scenarios.txt`'sini kullanıyor.

### 15.8 jq ile JSON parse

```groovy
def buildData = sh(
    returnStdout: true,
    script: "jq -r '.[] | select(.buildOrder==${env.BUILD_NUMBER})' allure-report/history/history-trend.json"
).trim()
```

`jq` — JSON için command-line filter. `returnStdout: true` — `sh` step'inin çıktısını Groovy değişkenine alır. Allure history JSON'dan bu build'in datasını çekiyor.

Çıktıdan total/passed/failed çekilip Slack mesajına gömülüyor.

---

## 16. Tasarım prensipleri

### 16.1 DRY (Don't Repeat Yourself)

- Selector tek yerde (page object constant'ı)
- Login akışı tek yerde (`LoginPage#login_as`)
- Driver kurulumu tek yerde (`BrowserHelper`)
- Config tek yerde (`ConfigLoader`)

### 16.2 Single Responsibility

| Dosya | Sorumluluğu |
|---|---|
| `config_loader.rb` | Sadece konfigürasyon okuma |
| `browser_helper.rb` | Sadece driver kayıt |
| `hooks.rb` | Sadece scenario lifecycle |
| `world.rb` | Sadece page object injection |
| `BasePage` | Sadece ortak Capybara wrapper'ları |
| `LoginPage` | Sadece login sayfası |

Her dosya tek bir nedenle değişir.

### 16.3 Configuration over Code

Yeni environment, yeni user, yeni browser eklemek için **kod yazmıyorsun, YAML değiştiriyorsun**. Bu, framework olgunluğunun kriteri.

### 16.4 Dependency Injection (World)

Step'ler page object'leri import etmiyor. Cucumber World mekanizması inject ediyor. Test edilmesi kolay, gevşek bağlı.

### 16.5 Convention over Configuration

Klasör yapısı belli, isimlendirme belli (`*_page.rb` → page object, `*_steps.rb` → step definition). Yeni gelen developer "bu nereye gider?" sormuyor.

### 16.6 Fail loud

`ConfigLoader.user('nonexistent')` exception fırlatıyor:

```ruby
raise "Unknown user role 'nonexistent'. Available: standard_user, locked_out_user, ..."
```

Sessiz nil dönmek yerine net hata mesajı — debugging zamanını kısaltır.

---

## 17. Dosya dosya proje turu

### Kök dizin

| Dosya | Ne yapıyor |
|---|---|
| `Gemfile` | Bağımlılık manifesti |
| `Gemfile.lock` | Sürüm kilit dosyası (`bundle install` üretir) |
| `Rakefile` | Task runner tanımları |
| `cucumber.yml` | Cucumber profile'ları |
| `Jenkinsfile` | CI/CD pipeline tanımı |
| `README.md` | Insan-okuması için hızlı başlangıç |
| `CLAUDE.md` | AI/Claude için proje kuralları |
| `LEARNING_GUIDE.md` | Bu dosya |
| `.gitignore` | Git'in görmezden geleceği dosyalar |

### `config/`

| Dosya | Ne yapıyor |
|---|---|
| `environments.yml` | Environment bazlı `base_url`, `browser`, `headless` |
| `users.yml` | Test kullanıcıları + shipping bilgileri |

### `features/`

| Dosya | Ne yapıyor |
|---|---|
| `login.feature` | Login senaryoları (smoke, locked_out, invalid) |
| `inventory.feature` | Ürün listesi senaryoları |
| `checkout.feature` | Sepete ekleme → checkout E2E |

### `features/step_definitions/`

| Dosya | Ne yapıyor |
|---|---|
| `login_steps.rb` | Login Gherkin satırlarını Ruby'ye bağlar |
| `inventory_steps.rb` | Inventory step'leri |
| `checkout_steps.rb` | Checkout step'leri |

### `features/support/`

| Dosya | Ne yapıyor |
|---|---|
| `env.rb` | Cucumber bootstrap — require'lar, Capybara init, Allure init |
| `config_loader.rb` | YAML + ENV okuyan singleton modül |
| `world.rb` | Page object accessor'larını World'e mixin |
| `hooks.rb` | Before/After scenario callback'leri |

### `pages/`

| Dosya | Ne yapıyor |
|---|---|
| `base_page.rb` | Tüm page object'lerin ortak parent'ı |
| `login_page.rb` | https://saucedemo.com/ sayfası |
| `inventory_page.rb` | /inventory.html sayfası |
| `cart_page.rb` | /cart.html sayfası |
| `checkout_info_page.rb` | /checkout-step-one.html (shipping form) |
| `checkout_overview_page.rb` | /checkout-step-two.html (özet) |
| `checkout_complete_page.rb` | /checkout-complete.html ("Thank you") |

### `helpers/`

| Dosya | Ne yapıyor |
|---|---|
| `browser_helper.rb` | Chrome/Firefox driver kayıtları |

### Otomatik üretilen dizinler

| Dizin | Ne yapıyor |
|---|---|
| `screenshots/` | Failure screenshot'ları |
| `reports/` | (Eski reporting için reserve, şu an boş) |
| `output/allure-results/` | Allure ham JSON sonuçları |
| `allure-report/` | Allure HTML rapor (allure CLI üretir) |
| `rerun_output/` | Worker bazlı rerun dosyaları + merged failed_scenarios.txt |
| `vendor/bundle/` | `bundle install --path vendor/bundle` çıktısı |

---

## 18. Gotchas ve sonraki adımlar

### 18.1 Verifiye edilmemiş kısımlar

Bu framework yazıldı ama henüz **gerçek bir çalışma yapılmadı.** İlk koşuşta görülebilecekler:

- `AllureCucumber::CucumberFormatter` class adı doğru mu? (Allure gem versiyonuna göre değişebilir, gerekirse `Allure::CucumberFormatter` denenebilir)
- SauceDemo'nun gerçek `data-test` attribute değerleri — tahmin olarak yazıldı, ilk koşuşta düzeltme gerekebilir
- `cucumber.yml` içindeki ERB syntax'ı versiyonel uyumsuzluk yapabilir

### 18.2 İlk koşuşta yapılacaklar

```powershell
bundle install                                  # gem'leri yükle
bundle exec cucumber features/login.feature     # ilk smoke
```

Eğer hata varsa:
- "constant LoginPage" → autoload sorunu, env.rb'daki require'a bak
- "data-test attribute not found" → selector güncellenmeli
- "Allure formatter class not found" → gem versiyonu veya class adı

### 18.3 Geliştirilebilir alanlar

- `DashboardPage` ayrı bir sınıf olarak çıkarılabilir (şu an InventoryPage "logged_in?" bakıyor)
- `.ruby-version` dosyası eklenerek takımda sabit Ruby versiyonu
- `parallel_tests` config dosyası (`config/parallel_tests.yml`) ile daha fine-grained dağıtım
- LambdaTest / Sauce Labs cloud entegrasyonu → `BrowserHelper`'a `remote_chrome` driver eklemek
- API helper'ları (`helpers/api_client.rb`) — UI test'i hızlandırmak için backend setup
- Slack notification için ayrı bir Jenkins shared library

### 18.4 Yaygın hatalar / debugging

**"undefined method 'login_page' for ..."**
→ `features/support/world.rb` yüklenmemiş ya da `World(PageObjects)` çağrılmamış

**"Capybara::ElementNotFound"**
→ Selector yanlış ya da element gelmeden bakıyorsun. Wait süresini artır ya da page_loaded? kontrolü ekle.

**"Selenium::WebDriver::Error::SessionNotCreatedError"**
→ Chrome ve ChromeDriver versiyonları uyumsuz. Selenium Manager'ı tetiklemek için `selenium-webdriver` gem'ini güncelle.

**Testler lokal'de geçiyor, CI'da fail**
→ %90 ihtimalle headless mode farklılığı. Lokal'i de headless çalıştır.

**Senaryolar paralel'de fail, tek başına geçiyor**
→ State paylaşımı var. Cookie, file system, ortak fixture. `Capybara.reset_sessions!` ve unique veri kullan.

---

Bu rehber projedeki her şeyi kapsar. Bir konsept aklında değilse buraya gel, ilgili bölüme bak. Yeni özellik eklerken hangi pattern'in nereye uyduğuna karar verirken de aynı şekilde — başvuru kaynağı olarak kullan.
