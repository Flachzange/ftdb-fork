require 'rails_helper'

RSpec.describe 'Return to the previous page after login', type: :request do
  let(:part) { Part.create!(part_group: PartGroup.create!(category: Category.create!(title: 'Kits'), title: 'Motor')) }
  let(:html) { { 'Accept' => 'text/html,application/xhtml+xml,*/*;q=0.8' } }

  def login_link
    Nokogiri::HTML(response.body).at_css('#header a[href*="sign_in"], #header a[href*="/login"]')['href']
  end

  describe FtdbAuth do
    it 'accepts local paths including nested query values' do
      ['/', '/parts/1/edit', '/parts?searchtext=a%26b&x=https://a.example/', '/loginhelp'].each do |path|
        expect(described_class.return_path(path)).to eq(path)
      end
    end

    it 'rejects foreign hosts, malformed values and login endpoints' do
      [nil, '', ['/parts'], 'parts', 'https://evil.example', 'javascript:alert(1)', '//evil.example',
       '/\\evil.example', '\\\\evil.example', "/\t/evil.example", "/parts\r\nX: y", "/parts\n", '/.//evil.example',
       '/..//evil.example', '/parts//evil', '/login', '/login?return_to=/', '/logout', '/oauth2/sign_out',
       "/#{'a' * 2000}"].each do |target|
        expect(described_class.return_path(target)).to be_nil, target.inspect
      end
    end
  end

  context 'with OAuth' do
    it 'links to the login with the current page and its query' do
      get '/about?a=1&b=x%26y', headers: html
      uri = URI.parse(login_link)
      expect(uri.path).to eq('/oauth2/sign_in')
      expect(Rack::Utils.parse_query(uri.query)).to eq('rd' => '/about?a=1&b=x%26y')
    end

    it 'keeps the plain link on the start page' do
      part
      get '/', headers: html
      expect(login_link).to eq('/oauth2/sign_in')
    end

    it 'redirects a protected page but keeps 401 for API and write requests' do
      get edit_part_path(part), headers: html
      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with("/oauth2/sign_in?rd=%2Fparts%2F#{part.id}%2Fedit")
      expect(response.headers['Cache-Control']).to include('no-store')

      get edit_part_path(part), headers: { 'Accept' => 'application/json' }
      expect(response).to have_http_status(:unauthorized)
      patch part_path(part), headers: html
      expect(response).to have_http_status(:unauthorized)
    end

    it 'does not send signed-in users without permission to the login' do
      user = User.create!(username: 'plain_reader', group: :user)
      allow_any_instance_of(PartsController).to receive(:get_user).and_return(user)
      get edit_part_path(part), headers: html
      expect(response).to have_http_status(:unauthorized)
    end

    it 'passes the target on when login is required' do
      allow(FtdbAuth).to receive(:required?).and_return(true)
      get '/parts?searchtext=motor', headers: html
      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with('/oauth2/sign_in?rd=%2Fparts%3Fsearchtext%3Dmotor')
    end
  end

  context 'with local accounts' do
    let(:required) { true }
    let(:password) { 'synthetic-password' }
    let!(:account) do
      User.local_accounts.create!(username: 'return_user', email: 'r@example.test', group: :editor, password: password)
    end

    before do
      allow(FtdbAuth).to receive(:local?).and_return(true)
      allow(FtdbAuth).to receive(:required?).and_return(required)
      Rails.application.reload_routes!
    end

    after do
      RSpec::Mocks.space.proxy_for(FtdbAuth).reset
      Rails.application.reload_routes!
    end

    def submit(secret = password)
      action = Nokogiri::HTML(response.body).at_css('main form')['action']
      post action, params: { username: account.username, password: secret }, headers: html
    end

    it 'returns to the requested page, also after a failed attempt' do
      target = "/parts/#{part.id}/edit?tab=1"
      get target, headers: html
      expect(response).to have_http_status(:see_other)
      follow_redirect!(headers: html)
      expect(login_link).to eq("/login?#{{ return_to: target }.to_query}")
      submit('wrong')
      expect(response).to have_http_status(:unauthorized)
      submit
      expect(response).to redirect_to(target)
      follow_redirect!(headers: html)
      expect(response).to have_http_status(:ok)
      get '/login', params: { return_to: '/about' }, headers: html
      expect(response).to redirect_to('/about')
    end

    it 'falls back to the start page for missing or foreign targets' do
      [nil, '//evil.example', 'https://evil.example/'].each do |target|
        post '/login', params: { username: account.username, password: password, return_to: target }.compact, headers: html
        expect(response).to redirect_to('/')
        get '/login', params: { return_to: target }.compact, headers: html
        expect(response).to redirect_to('/')
      end
    end

    context 'with CSRF protection' do
      around do |example|
        previous = ActionController::Base.allow_forgery_protection
        ActionController::Base.allow_forgery_protection = true
        example.run
      ensure
        ActionController::Base.allow_forgery_protection = previous
      end

      def submit_form(form)
        post form['action'], headers: html, params: {
          username: account.username, password: password,
          authenticity_token: form.at_css('[name=authenticity_token]')['value']
        }
      end

      def login_form(target = '/about')
        get '/login', params: { return_to: target }, headers: html
        Nokogiri::HTML(response.body).at_css('main form')
      end

      it 'offers a fresh form when the session of the login page has expired' do
        form = login_form
        reset!
        submit_form(form)
        expect(response).to redirect_to('/login?return_to=%2Fabout')
        expect(account.reload.last_login_at).to be_nil
        follow_redirect!(headers: html)
        expect(response.body).to include(I18n.t('local_auth.stale_form'))
        submit_form(Nokogiri::HTML(response.body).at_css('main form'))
        expect(response).to redirect_to('/about')
      end

      it 'continues to the target of a second window after signing in in the first one' do
        first = login_form('/my_parts')
        second = login_form('/about')
        submit_form(first)
        expect(response).to redirect_to('/my_parts')
        submit_form(second)
        expect(response).to redirect_to('/login?return_to=%2Fabout')
        follow_redirect!(headers: html)
        expect(response).to redirect_to('/about')
        follow_redirect!(headers: html)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('data-user="return_user"')
        expect(response.body).not_to include(I18n.t('local_auth.stale_form'))
      end

      it 'continues to the target when the form is submitted twice' do
        form = login_form
        2.times { submit_form(form) }
        follow_redirect!(headers: html)
        expect(response).to redirect_to('/about')
      end
    end

    context 'when reading is public' do
      let(:required) { false }

      it 'redirects protected pages and keeps 401 for JSON' do
        get '/my_parts', headers: html
        expect(response.location).to end_with('/login?return_to=%2Fmy_parts')
        get '/my_parts.json', headers: html
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
