require 'rails_helper'

RSpec.describe 'Data quality', type: :request do
  let(:html) { { 'Accept' => 'text/html' } }
  let(:kits) { Category.create!(title: 'Baukästen') }
  let(:area) { Category.create!(title: 'Modellbau', parent: kits) }
  let(:statik) { Category.create!(title: 'Statik', parent: area) }
  let(:single) { Category.create!(title: 'Einzelteile') }

  def sign_in(group)
    user = User.create!(username: group.to_s, group: group)
    allow_any_instance_of(ApplicationController).to receive(:get_user).and_return(user)
  end

  def article(title, numbers, category: statik, group: nil)
    part = Part.new(part_group: group || PartGroup.create!(title: title, category: category))
    numbers.each { |number, year| part.hist_numbers.build(number: number, year: year) }
    part.valid? # sets year and number
    # Existing records do not all meet today's validations.
    part.save!(validate: false)
    part
  end

  def period(part, from, til)
    part.prod_periods.destroy_all
    part.prod_periods.build(from: from, until: til).save!(validate: false)
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def listed(check, **query)
    get "/data_quality/#{check}", params: query, headers: html
    page.css('tbody tr td:first-child').map(&:text)
  end

  describe 'access' do
    it 'sends guests to the login and refuses readers' do
      %w[/data_quality /data_quality/without_image].each do |path|
        get path, headers: html
        expect(response).to have_http_status(:see_other)
        get path, headers: { 'Accept' => 'application/json' }
        expect(response).to have_http_status(:unauthorized)
      end
      sign_in(:user)
      get '/data_quality', headers: html
      expect(response.status).to be_in([401, 403])
      get '/about', headers: html
      expect(page.at_css('a[href="/data_quality"]')).to be_nil
    end

    it 'is linked in the menu for editors and admins' do
      %i[editor admin].each do |group|
        sign_in(group)
        get '/data_quality', headers: html
        expect(response).to have_http_status(:ok)
        expect(page.at_css('.dropdown-menu a[href="/data_quality"]')).to be_present
      end
    end
  end

  describe 'checks' do
    before { sign_in(:editor) }

    it 'finds missing years, images and series' do
      article('Ohne Jahr', [])
      article('Lose', [['1', 1970]], category: kits)
      article('Bereich', [['2', 1970]], category: area)
      article('Stein', [['3', 1970]], category: single)
      expect(listed('without_year')).to eq(['Ohne Jahr'])
      expect(listed('without_series')).to eq(%w[Lose Bereich])
      expect(listed('without_image').size).to eq(4)
    end

    it 'finds kits outside the kit category' do
      stone = article('Stein', [['1', 1970]], category: single)
      article('Kasten', [['2', 1970]]).update_columns(model_count: 3)
      article('Werberoboter', [['3', 1970]], category: Category.create!(title: 'Werbung')).update_columns(model_count: 1)
      PartListEntry.create!(part: article('Anleitung', [['4', 1970]], category: Category.create!(title: 'Anleitungen')), item: stone, amount: 1)
      expect(listed('kit_elsewhere')).to contain_exactly('Werberoboter', 'Anleitung')
    end

    it 'does not take the end of a number for a missing one' do
      article('Ende', [['1', 1970], ['', 1972]])
      article('Fehlt', [['', 1970]])
      article('Kein Eintrag', [])
      article('Zweimal', [['2', 1970], ['', 1972], ['', 1974]])
      expect(listed('without_number')).to eq(['Fehlt', 'Kein Eintrag', 'Zweimal'])
    end

    it 'finds contradictory years' do
      period(article('Richtig', [['1', 1970], ['2', 1971]]), 1970, nil)
      period(article('Gleiches Jahr', [['3', 1970], ['', 1970]]), 1970, nil)
      period(article('Rückwärts', [['4', 1978]]), 1978, 1977)
      period(article('Später', [['5', 1970]]), 1975, nil)
      expect(listed('reversed_numbers')).to eq(['Gleiches Jahr'])
      expect(listed('reversed_period')).to eq(['Rückwärts'])
      expect(listed('different_start')).to eq(['Später'])
    end

    it 'separates placeholders from numbers shared by different groups' do
      first = article('Erster', [['30100', 1970]])
      article('Variante', [['30200', 1970]])
      article('Variante', [['30200', 1971]], group: PartGroup.find_by!(title: 'Variante'))
      article('Zweiter', [['30100', 1960]])
      article('Strich', [['-', 1970]])
      2.times { |index| article("Unvollständig #{index}", [['3965X', 1970]]) }
      expect(listed('shared_number')).to eq(%w[Erster Zweiter])
      expect(listed('placeholder_number')).to eq(['Strich', 'Unvollständig 0', 'Unvollständig 1'])
      expect(listed('early_year')).to eq(['Zweiter'])
      listed('shared_number')
      expect(page.at_css("a[href='/parts/#{first.id}/edit']")).to be_present
    end

    it 'filters by main category' do
      article('Kasten', [['1', 1970]])
      article('Stein', [['2', 1970]], category: single)
      expect(listed('without_image', category: single.id)).to eq(['Stein'])
      get '/data_quality', headers: html
      link = page.at_css("a[href='/data_quality/without_image?category=#{kits.id}']")
      expect(link.text).to eq('1')
    end

    it 'rejects unknown checks and categories' do
      ['/data_quality/unknown', '/data_quality/without_image?category=0'].each do |path|
        get path, headers: html
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
