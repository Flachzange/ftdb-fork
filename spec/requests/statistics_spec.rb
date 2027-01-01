require 'rails_helper'

RSpec.describe 'Statistics', type: :request do
  let(:html) { { 'Accept' => 'text/html' } }
  let(:root) { Category.create!(title: 'Baukästen') }
  let(:area) { Category.create!(title: 'Modellbau', parent: root) }
  let(:statik) { Category.create!(title: 'Statik', parent: area) }
  let(:other) { Category.create!(title: 'Einzelteile') }

  def article(title, numbers, category: statik)
    part = Part.new(part_group: PartGroup.create!(title: title, category: category))
    numbers.each { |number, year| part.hist_numbers.build(number: number, year: year) }
    # Existing records do not all meet today's validations.
    part.valid? # sets year and number
    part.save!(validate: false)
    part
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def listed(list, group = 'kits')
    get "/statistics/#{list}/#{group}", headers: html
    page.css('tbody tr td:first-child').map(&:text)
  end

  it 'counts the kits per series and year and links to them' do
    2.times { |index| article("Kasten #{index}", [["A#{index}", 1970]]) }
    article('Ohne', [])
    get '/statistics', headers: html
    row = page.css('.statistics-matrix tr').find { |candidate| candidate.at_css('th').text == 'Statik' }
    cell = row.at_css('td.level-1 a')
    expect(cell.text).to eq('2')
    expect(cell['href']).to eq("/kits/years/1970#series-#{statik.id}")
    expect(row.css('td').to_a.first(2).map(&:text)).to eq(%w[3 1])
    get '/kits/years/1970', headers: html
    expect(page.at_css("#series-#{statik.id}")).to be_present
  end

  it 'works without kits and is linked in the menu' do
    article('Stein', [['1', 1970]], category: other)
    get '/statistics', headers: html
    expect(response).to have_http_status(:ok)
    expect(page.at_css('.statistics-matrix')).to be_nil
    expect(page.at_css('.dropdown-menu a[href="/statistics"]')).to be_present
    expect(listed('without_image', 'others')).to eq(['Stein'])
  end

  it 'lists missing years, series and placeholder years' do
    article('Ohne Jahr', [])
    article('Platzhalter', [['1', 1960]])
    article('Ohne Reihe', [['2', 1970]], category: root)
    expect(listed('without_year')).to eq(['Ohne Jahr'])
    expect(listed('early_year')).to eq(['Platzhalter'])
    expect(listed('without_series')).to eq(['Ohne Reihe'])
  end

  it 'does not take the end of a number for a missing one' do
    article('Ende', [['1', 1970], ['', 1972]])
    article('Fehlt', [['', 1970]])
    article('Zweimal', [['2', 1970], ['', 1972], ['', 1974]])
    expect(listed('without_number')).to eq(%w[Fehlt Zweimal])
  end

  it 'finds periods that end before they begin' do
    article('Richtig', [['1', 1970], ['2', 1971]])
    article('Gleiches Jahr', [['3', 1970], ['', 1970]])
    period = article('Zeitraum', [['4', 1970]])
    period.prod_periods.destroy_all
    period.prod_periods.build(from: 1978, until: 1977).save!(validate: false)
    expect(listed('reversed_period')).to eq(['Gleiches Jahr', 'Zeitraum'])
  end

  it 'shows edit links to editors only' do
    article('Ohne Jahr', [])
    listed('without_year')
    expect(response.body).not_to include('/edit')
    allow_any_instance_of(ApplicationController).to receive(:get_user).and_return(User.create!(username: 'editor', group: :editor))
    listed('without_year')
    expect(page.at_css('tbody a[href$="/edit"]')).to be_present
  end

  it 'rejects unknown lists' do
    %w[/statistics/unknown/kits /statistics/without_year/unknown].each do |path|
      get path, headers: html
      expect(response).to have_http_status(:not_found)
    end
  end
end
