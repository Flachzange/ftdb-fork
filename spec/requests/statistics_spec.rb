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
    expect(response.body).to include(I18n.t('statistics.empty'))
  end
end
