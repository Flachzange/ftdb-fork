require 'rails_helper'

RSpec.describe 'Kit tiles', type: :request do
  let(:html) { { 'Accept' => 'text/html' } }
  let(:root) { Category.create!(title: 'Baukästen') }
  let(:area) { Category.create!(title: 'Modellbau', parent: root) }
  let(:statik) { Category.create!(title: 'Statik', parent: area) }

  def kit(title, year, category: statik, image: false, group: nil, **attributes)
    numbers = year ? [{ number: "N#{title}", year: year }] : []
    part = Part.create!(part_group: group || PartGroup.create!(title: title, category: category), hist_numbers_attributes: numbers, **attributes)
    if image
      file = { io: StringIO.new('image'), filename: "#{title}.png", content_type: 'image/png', identify: false }
      part.update!(image: part.attachments.create!(title: 'Box', file: file))
    end
    part
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def tiles
    page.css('.kit-tile strong').map(&:text)
  end

  it 'keeps the article table as the start page without kits' do
    Category.create!(title: 'Einzelteile')
    get '/', headers: html
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('search-table')
  end

  it 'shows decades and series, but keeps API requests and searches on the article table' do
    kit('Statik 100', 1970)
    get '/', headers: html
    expect(tiles).to eq(['1970er', I18n.t('kit_tiles.search'), 'Statik'])
    get '/?keyword=Statik', headers: html
    expect(response.body).to include('search-table')
    get '/', headers: { 'Accept' => 'application/json' }
    expect(response.parsed_body['content'].size).to eq(1)
  end

  it 'names the first decade after the first year and ignores placeholder years' do
    kit('Grundkasten', 1966)
    kit('Platzhalter', 1960)
    get '/', headers: html
    expect(tiles.first).to eq('1966 bis 1969')
    get '/kits/decades/1960', headers: html
    expect(tiles).to eq(['1966'])
    get '/kits/years/1960', headers: html
    expect(response).to have_http_status(:not_found)
  end

  it 'counts variants once in their earliest year, except those with their own name' do
    first = kit('Statik 100', 1970)
    kit('later', 1975, group: first.part_group)
    kit('named', 1975, group: first.part_group, alternative_title: 'Statik 100 rot')
    get '/kits/years/1970', headers: html
    expect(tiles).to eq(['Statik 100'])
    expect(response.body).to include(I18n.t('kit_tiles.more_editions', years: '1975'))
    get '/kits/years/1975', headers: html
    expect(tiles).to eq(['Statik 100 rot'])
  end

  it 'lists a series by year with undated kits last' do
    kit('Ohne', nil)
    kit('Neu', 1979)
    kit('Alt', 1970)
    get "/kits/series/#{statik.id}", headers: html
    expect(tiles).to eq(%w[Alt Neu Ohne])
    get "/kits/series/#{Category.create!(title: 'Leer', parent: area).id}", headers: html
    expect(response).to have_http_status(:not_found)
  end

  it 'collects kits without a series' do
    kit('Universal', 2025, category: root)
    kit('Statik', 2025)
    get '/kits/series', headers: html
    expect(tiles).to include('Statik', I18n.t('kit_tiles.other', name: 'Baukästen'))
    get "/kits/series/#{root.id}", headers: html
    expect(tiles).to eq(['Universal'])
  end

  describe 'cover' do
    def cover(kits_config)
      stub_const('KitCatalog::TILES', KitCatalog::TILES.merge('years' => kits_config))
      catalog = KitCatalog.new
      catalog.cover(:years, 1970, catalog.in_year(1970))
    end

    it 'uses the configured article' do
      kit('Groß', 1970, image: true, model_count: 9)
      chosen = kit('Typisch', 1970, image: true)
      expect(cover(1970 => chosen.id)).to eq(chosen.id)
    end

    it 'falls back to the kit with most models if the article is missing, lacks an image or belongs elsewhere' do
      kit('Klein', 1970, image: true)
      large = kit('Groß', 1970, image: true, model_count: 9)
      bare = kit('Ohne Bild', 1970, model_count: 20)
      other = kit('Anderes Jahr', 1971, image: true)
      [0, bare.id, other.id].each { |id| expect(cover(1970 => id)).to eq(large.id) }
    end

    it 'shows a resized image, or an icon if no kit has one' do
      kit('Mit Bild', 1970, image: true)
      kit('Ohne Bild', 1971)
      get '/kits/decades/1970', headers: html
      images = page.css('.kit-tile-image')
      expect(images[0].at_css('img')['src']).to include('/rails/active_storage/representations/')
      expect(images[1].at_css('i.bi-box-seam')).to be_present
    end
  end

  it 'configures a cover for every featured series and year' do
    expect(KitCatalog::TILES['series'].keys).to include(*KitCatalog::TILES['featured'])
    expect(KitCatalog::TILES['years'].keys).to eq((1966..2026).to_a)
  end
end
