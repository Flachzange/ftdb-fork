require 'rails_helper'

RSpec.describe 'My kits', type: :request do
  let(:html) { { 'Accept' => 'text/html' } }
  let(:json) { { 'Accept' => 'application/json' } }
  let(:root) { Category.create!(title: 'Baukästen') }
  let(:series) { Category.create!(title: 'Statik', parent: root) }
  let(:parts) { Category.create!(title: 'Einzelteile') }
  let(:user) { User.create!(username: 'collector', group: :user) }

  def article(title, category: series, year: nil, **attributes)
    numbers = year ? [{ number: "N#{title}", year: year }] : []
    Part.create!(part_group: PartGroup.create!(title: title, category: category), hist_numbers_attributes: numbers, **attributes)
  end

  def sign_in
    allow_any_instance_of(ApplicationController).to receive(:get_user).and_return(user)
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def tiles
    page.css('.kit-tile strong').map(&:text)
  end

  it 'sends guests to the login' do
    get '/my_kits', headers: html
    expect(response).to have_http_status(:see_other)
    expect(response.location).to include('rd=%2Fmy_kits')
    get '/my_kits', headers: { 'Accept' => 'application/json' }
    expect(response).to have_http_status(:unauthorized)
  end

  it 'shows only own kits in stock, by year, with count and comment' do
    sign_in
    late = article('Statik 300', year: 1975)
    early = article('Statik 100', year: 1970)
    undated = article('Direkt', category: root)
    brick = article('Baustein 30', category: parts)
    inner = article('Enthalten', year: 1970)
    late.part_list.create!(item: inner, amount: 1)
    user.my_parts.create!(part: late, count: 2, comment: 'Dachboden <b>links</b>')
    user.my_parts.create!(part: undated, count: 1)
    user.my_parts.create!(part: early, count: 1)
    user.my_parts.create!(part: brick, count: 5)
    user.my_parts.create!(part: article('Wunsch'), count: 0, comment: 'gesucht')
    User.create!(username: 'other', group: :user).my_parts.create!(part: article('Fremd'), count: 1)

    get '/my_kits/all', headers: html
    expect(response).to have_http_status(:ok)
    expect(tiles).to eq(['Statik 100', 'Statik 300', 'Direkt'])
    tile = page.css('.kit-tile')[1]
    expect(tile['href']).to eq("/parts/#{late.id}")
    expect(tile.text).to include('NStatik 300 · 1975', 'Anzahl: 2', 'Dachboden <b>links</b>')
  end

  it 'keeps a kit outside the kit category under the own parts' do
    sign_in
    root
    gift = article('Werberoboter', category: Category.create!(title: 'Werbung'), model_count: 1)
    user.my_parts.create!(part: gift, count: 1)

    get '/my_kits/all', headers: html
    expect(tiles).to be_empty
    get '/my_parts/single_parts', headers: json
    expect(response.parsed_body.map { |part| part['id'] }).to eq([gift.id])
  end

  it 'lists the contents of kits but not the kits under the own parts' do
    sign_in
    kit = article('Statik 100', year: 1970)
    brick = article('Baustein 30', category: parts)
    kit.part_list.create!(item: brick, amount: 4)
    noted = article('Wunsch')
    user.my_parts.create!(part: kit, count: 2)
    user.my_parts.create!(part: brick, count: 1)
    user.my_parts.create!(part: noted, count: 0, comment: 'gesucht')

    get '/my_parts', headers: html
    expect(response.body).to include('urlpath="/my_parts/single_parts"')
    get '/my_parts/single_parts', headers: json
    expect(response.parsed_body.map { |part| [part['id'], part['my_part']['count']] }).to eq([[brick.id, 9]])
    get '/my_parts', headers: json
    expect(response.parsed_body.map { |part| part['id'] }).to contain_exactly(kit.id, brick.id, noted.id)
    get '/my_kits', headers: json
    expect(response.parsed_body.map { |part| part['id'] }).to contain_exactly(kit.id, noted.id)
    get '/my_parts.pdf'
    expect(response.body).to start_with('%PDF')
  end

  it 'rejects guests on the data of the own parts instead of failing' do
    part = article('Baustein 30', category: parts)
    expect { post '/my_parts', params: { my_part: { part_id: part.id, count: 1 } }, as: :json }.not_to change(MyPart, :count)
    expect(response).to have_http_status(:unauthorized)
    %w[/my_parts.json /my_parts/single_parts /my_parts.pdf].each do |path|
      get path, headers: json
      expect(response).to have_http_status(:unauthorized)
    end
    get '/my_parts', headers: html
    expect(response).to have_http_status(:ok)
  end

  it 'loads the production periods of the own parts at once' do
    sign_in
    root
    kit = article('Statik 100', year: 1970)
    user.my_parts.create!(part: kit, count: 1)
    add = lambda do |title|
      user.my_parts.create!(part: article(title, category: parts, prod_periods_attributes: [{ from: 1970, until: 1980 }]), count: 1)
      kit.part_list.create!(item: article("#{title} im Kasten", category: parts), amount: 1)
    end
    periods = lambda do
      queries = 0
      count = ->(*, payload) { queries += 1 if payload[:sql].include?('FROM "prod_periods"') }
      ActiveSupport::Notifications.subscribed(count, 'sql.active_record') { get '/my_parts/single_parts', headers: json }
      expect(response.parsed_body.map { |part| part['prod_periods'] }).to include([{ 'from' => 1970, 'until' => 1980 }])
      queries
    end
    add.call('A')
    before = periods.call
    3.times { |index| add.call("B#{index}") }
    expect(periods.call).to eq(before)
  end

  it 'explains how to add kits when there are none' do
    sign_in
    %w[/my_kits /my_kits/all].each do |path|
      get path, headers: html
      expect(tiles).to be_empty
      expect(response.body).to include(I18n.t('part.articleCountsSingle'))
    end
    get '/my_kits', headers: { 'Accept' => 'application/json' }
    expect(response.parsed_body).to eq([])
  end

  it 'groups own kits by decade and series, each variant in its own year' do
    sign_in
    first = article('Statik 100', year: 1970)
    later = Part.create!(part_group: first.part_group, hist_numbers_attributes: [{ number: 'L', year: 1981 }])
    article('Nicht im Bestand', year: 1990)
    undated = article('Direkt', category: root)
    [first, later, undated].each { |part| user.my_parts.create!(part: part, count: 1) }

    get '/my_kits', headers: html
    expect(tiles).to eq(['1970er', '1980er', 'Statik', 'Baukästen: Weitere'])
    expect(page.css('.kit-tile').map { |link| link['href'] }).to eq(
      ['/my_kits/decades/1970', '/my_kits/decades/1980', "/my_kits/series/#{series.id}", "/my_kits/series/#{root.id}"]
    )
    get '/my_kits/decades/1980', headers: html
    expect(page.css('.kit-tile').map { |link| link['href'] }).to eq(["/parts/#{later.id}"])
    get "/my_kits/series/#{series.id}", headers: html
    expect(page.css('.kit-tile').map { |link| link['href'] }).to eq(["/parts/#{first.id}", "/parts/#{later.id}"])
    get '/my_kits/decades/1990', headers: html
    expect(response).to have_http_status(:not_found)
  end

  it 'offers the kits as a table and as a PDF' do
    sign_in
    kit = article('Statik 100', year: 1970)
    kit.part_list.create!(item: article('Baustein 30', category: parts), amount: 4)
    user.my_parts.create!(part: kit, count: 2, comment: 'Regal')

    get '/my_kits/table', headers: html
    expect(response.body).to include('search-table', 'urlpath="/my_kits"')
    get '/my_kits', headers: { 'Accept' => 'application/json' }
    expect(response.parsed_body.map { |part| [part['id'], part['my_part']] }).to eq([[kit.id, { 'count' => 2, 'comment' => 'Regal' }]])
    get '/my_kits.pdf'
    expect(response.body).to start_with('%PDF')
  end

  it 'links both pages in the user menu and as tabs' do
    sign_in
    %w[/my_kits /my_parts].each do |path|
      get path, headers: html
      expect(page.css('#usermenu .dropdown-item').map { |link| link['href'] }).to eq(%w[/my_kits /my_parts])
      expect(page.css('.nav-tabs .nav-link.active').map { |link| link['href'] }).to eq([path])
    end
  end
end
