require 'rails_helper'

RSpec.describe 'Article page', type: :request do
  let(:category) { Category.create!(title: 'Parts') }
  let(:group) { PartGroup.create!(category: category, title: 'Block', weight: 1234.567, length: 440, height: 80.5) }
  let(:part) { Part.create!(part_group: group, color1: :yellow) }
  let(:user) { nil }

  before { allow_any_instance_of(PartsController).to receive(:get_user).and_return(user) }

  def page
    get part_path(part), headers: { 'Accept-Language' => 'de' }
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body)
  end

  def master_data
    list = page.at_css('#masterData dl')
    list.css('dt').zip(list.css('dd')).to_h { |label, value| [label.text, value.css('div').map(&:text)] }
  end

  def add_numbers(*entries)
    PartHistNumber.insert_all!(entries.map { |number, year| { part_id: part.id, number: number, year: year, created_at: Time.current, updated_at: Time.current } })
  end

  def number_rows
    master_data.find { |label, _| label.start_with?(I18n.t('part.hist_numbers.one')) }.last
  end

  it 'reads an entry without a number as the end of the number before it' do
    add_numbers(['75302', 2007], ['', 2016], ['215786', 2025])
    part.update_columns(current_number: '215786', year: 2007)
    expect(number_rows).to eq(['75302 (2007-2015)', '215786 (2025)'])
    expect(page.at_css('.master-data-main').text.squish).to include("215786 (#{I18n.t('part.other_numbers', numbers: '75302')})")
  end

  it 'keeps a period that runs backwards visible' do
    add_numbers(['75300', 2007], ['136528', 2009], ['', 2009])
    expect(number_rows).to eq(['75300 (2007-2008)', '136528 (2009-2008)'])
  end

  it 'shows the year of an entry without a number that ends nothing' do
    add_numbers([nil, 2012])
    expect(number_rows).to eq(["#{I18n.t('part.no_number')} (2012)"])
  end

  it 'shows all periods and does not hide a reversed one' do
    ProdPeriod.insert_all!([[1990, 1980], [1995, nil]].map { |from, to| { part_id: part.id, from: from, until: to, created_at: Time.current, updated_at: Time.current } })
    expect(master_data[I18n.t('part.prod_periods.other')]).to eq(['1990-1980', '1995-'])
  end

  it 'does not round the weight and names incomplete measures' do
    data = master_data
    expect(data[I18n.t('part.weight')]).to eq(['1234,567'])
    expect(data[I18n.t('part.dimensions')]).to eq(['Länge 440, Höhe 80,5'])
    group.update_columns(width: 20)
    expect(master_data[I18n.t('part.dimensions')]).to eq(['440x20x80,5'])
  end

  it 'keeps empty fields and a negative bio flag in the list' do
    data = master_data
    expect(data[I18n.t('part.bio')]).to eq([I18n.t('bio.false')])
    expect(data).to include(I18n.t('part.language') => [], I18n.t('part.price') => [])
  end

  it 'shows a foreign price together with the base price' do
    part.update_columns(price_cents: 48895, price_currency: 'DEM', base_price: 250)
    expect(master_data[I18n.t('part.price')]).to eq(['488,95 DEM (250,00 EUR)'])
  end

  it 'does not repeat what stands above the list' do
    add_numbers(['31003', 1966])
    part.update_columns(current_number: '31003', year: 1966, language: Part::LANGUAGES.index(:de))
    expect(master_data.keys).to eq(%w[part.prod_periods.other part.bio part.weight part.dimensions part.price].map { |key| I18n.t(key) })
    expect(page.at_css('.master-data-main').text.squish).to eq("#{I18n.t('part.hist_numbers.one')} 31003 #{I18n.t('part.year')} 1966 #{I18n.t('part.colors')} gelb #{I18n.t('part.language')} deutsch")
  end

  it 'keeps the number line when its year differs from the one above' do
    add_numbers(['31003', 1966])
    part.update_columns(current_number: '31003', year: 1970)
    expect(number_rows).to eq(['31003 (1966)'])
  end

  it 'puts the attachments behind all other sections' do
    Attachment.create!(part: part, title: 'Scan', link: 'https://example.org/scan')
    html = page
    expect(html.at_css('#accordionPartsShow').xpath('following::section[@id="attachments"]').text).to include('Scan')
    expect(html.at_css('#my_part_single_count')).to be_nil
  end

  it 'renders a saved version with the same list' do
    part.update!(hist_numbers_attributes: [{ number: '31003', year: 1966 }])
    part.create_snapshot!
    allow_any_instance_of(PartsController).to receive(:get_user).and_return(User.create!(username: 'boss', group: :admin))
    get "/parts/#{part.id}/showhist/0", headers: { 'Accept-Language' => 'de' }
    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css('.master-data-main').text).to include('31003', '1966')
  end

  context 'when signed in as an administrator' do
    let(:user) { User.create!(username: 'chief', group: :admin) }

    it 'keeps the change history at the very end' do
      html = page
      expect(html.at_css('#attachments').xpath('following::*[@id="accordionHistory"]').text).to include(I18n.t('history'))
      expect(html.at_css('#accordionHistory').xpath('following::section')).to be_empty
    end

    it 'marks the opened history as open, so that the first click closes it' do
      get part_path(part, accordion: 'history')
      html = Nokogiri::HTML(response.body)
      expect(html.at_css('#collapseHistory')['class'].split).to include('collapse', 'show')
      expect(html.at_css('#headingHistory button')['aria-expanded']).to eq('true')
    end
  end

  context 'when signed in' do
    let(:user) { User.create!(username: 'collector', group: :editor) }

    it 'counts single parts and parts from own kits' do
      kit = Part.create!(part_group: PartGroup.create!(category: category, title: 'Kit'))
      PartListEntry.create!(part: kit, item: part, amount: 4)
      MyPart.create!(user: user, part: kit, count: 2)
      MyPart.create!(user: user, part: part, count: 3, comment: 'Box 7')
      html = page
      expect(html.at_css('#my_part_single_count')['value']).to eq('3')
      expect(html.at_css('#my_part_included_count').text).to eq('8')
      expect(html.at_css('#mycomment').text).to include('Box 7')
    end
  end
end
