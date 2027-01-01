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

  it 'lists every number entry with its stored year, also entries without a number' do
    PartHistNumber.insert_all!([['75300', 2007], ['136528', 2009], ['', 2009]].map { |number, year| { part_id: part.id, number: number, year: year, created_at: Time.current, updated_at: Time.current } })
    part.update_columns(current_number: '136528', year: 2007)
    expect(master_data[I18n.t('part.hist_numbers.other')]).to contain_exactly('75300 (2007)', '136528 (2009)', "#{I18n.t('part.no_number')} (2009)")
    expect(page.at_css('.master-data-main').text.squish).to include("136528 (#{I18n.t('part.other_numbers', numbers: '75300')})")
  end

  it 'shows all periods and does not hide a reversed one' do
    ProdPeriod.insert_all!([[1990, 1980], [1995, nil]].map { |from, to| { part_id: part.id, from: from, until: to, created_at: Time.current, updated_at: Time.current } })
    expect(master_data[I18n.t('part.prod_periods.other')]).to eq(['1990-1980', '1995-'])
  end

  it 'neither rounds the weight nor drops the position of a missing measure' do
    data = master_data
    expect(data[I18n.t('part.weight')]).to eq(['1234,567'])
    expect(data[I18n.t('part.dimensions_order')]).to eq(['440 x – x 80,5'])
  end

  it 'keeps empty fields and a negative bio flag in the list' do
    data = master_data
    expect(data[I18n.t('part.bio')]).to eq([I18n.t('bio.false')])
    expect(data).to include(I18n.t('part.language') => [], I18n.t('part.year') => [], I18n.t('part.price') => [], I18n.t('part.current_number') => [])
  end

  it 'shows a foreign price together with the base price' do
    part.update_columns(price_cents: 48895, price_currency: 'DEM', base_price: 250)
    expect(master_data[I18n.t('part.price')]).to eq(['488,95 DEM (250,00 EUR)'])
  end

  it 'puts the attachments behind all other sections' do
    Attachment.create!(part: part, title: 'Scan', link: 'https://example.org/scan')
    html = page
    expect(html.at_css('a[href="#attachments"]').text).to include(I18n.t('attachments.one', count: 1))
    expect(html.at_css('#accordionPartsShow').xpath('following::section[@id="attachments"]').text).to include('Scan')
    expect(html.at_css('#my_part_single_count')).to be_nil
  end

  it 'renders a saved version with the same list' do
    part.update!(hist_numbers_attributes: [{ number: '31003', year: 1966 }])
    part.create_snapshot!
    allow_any_instance_of(PartsController).to receive(:get_user).and_return(User.create!(username: 'boss', group: :admin))
    get "/parts/#{part.id}/showhist/0", headers: { 'Accept-Language' => 'de' }
    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css('#masterData').text).to include('31003 (1966)')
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
