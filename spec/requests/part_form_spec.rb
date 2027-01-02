require 'rails_helper'

RSpec.describe 'Editing articles', type: :request do
  let(:kits) { Category.create!(title: 'Baukästen') }
  let(:series) { Category.create!(title: 'Profi', parent: Category.create!(title: 'Advanced', parent: kits)) }
  let(:parts) { Category.create!(title: 'Einzelteile') }
  let(:group) { PartGroup.create!(category: series, title: 'Solar', remarks: 'Shared') }
  let(:part) { Part.create!(part_group: group, hist_numbers_attributes: [{ number: '77', year: 2018 }]) }
  let(:user) { User.create!(username: 'form_editor', group: :editor) }

  before { allow_any_instance_of(PartsController).to receive(:get_user) { user } }

  def save(attrs)
    patch part_path(part), params: { part: attrs }
  end

  def html(path)
    get path, headers: { 'Accept-Language' => 'de' }
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body)
  end

  def form(path = edit_part_path(part))
    html(path)
  end

  def json(path)
    get path, headers: { 'Accept' => 'application/json' }
    JSON.parse(response.body)
  end

  describe 'layout' do
    let!(:other) { Part.create!(part_group: group, color1: :red, hist_numbers_attributes: [{ number: '55', year: 2013 }]) }
    let(:own_fields) { %w[alternative_title english_title weight length width height inlay] }

    def own_field(page, name)
      page.at_css("[name=\"part[#{name}]\"]:not([type=hidden])")
    end

    it 'repeats the shared values next to them and links the other variants' do
      group.update!(english_title: 'Sun', weight: 226, inlay: 'tray')
      part
      page = form
      expect(page.at_css('.compare-head h2').text).to include('alle 2 Varianten')
      link = page.at_css('#otherVariants a')
      expect([link['href'], link.text]).to eq([part_path(other), '55 rot (2013)'])
      expect(own_fields.map { |name| own_field(page, name) }).to all(satisfy { |field| field.key?('disabled') })
      expect(%w[alternative_title english_title weight].map { |name| own_field(page, name)['value'] }).to eq(['Solar', 'Sun', '226.0'])
      expect(own_field(page, 'inlay').at_css('[selected]')['value']).to eq('tray')
      page.css('[data-shared]').each { |field| expect(page.css("#partForm [name=\"#{field['data-shared']}\"]").size).to eq(1) }
    end

    it 'opens the values that differ' do
      part.update!(alternative_title: 'Own', own_measures: true, weight: 300)
      page = form
      expect(own_fields.reject { |name| own_field(page, name).key?('disabled') }).to eq(%w[alternative_title weight length width height])
      expect(own_field(page, 'length')['value']).to be_nil
    end

    it 'shows each value once while there is nothing to differ from' do
      other.destroy
      group.update!(remarks: nil)
      page = form
      expect(page.css('[data-own-value], .compare-own.compare-head')).to be_empty
      expect(page.at_css('.compare-head').text).to include('keine weiteren Varianten')
      expect(page.css('.compare textarea').map { |field| field['name'] }).to eq(['part[remarks]'])
      group.update!(remarks: 'Shared')
      expect(form.css('.compare textarea').map { |field| field['name'] }).to eq(['part[part_group_attributes][remarks]', 'part[remarks]'])
      part.update!(own_inlay: true, inlay: 'tray')
      page = form
      expect(page.css('[data-own-value]').size).to eq(4)
      expect(page.at_css('#otherVariants').text).to include('keine weiteren Varianten')
    end

    it 'starts with the numbers and periods, one heading for all rows' do
      part.hist_numbers.create!(number: '78', year: 2020)
      page = form
      expect(page.css('#partForm section').first['id']).to eq('partNumbers')
      expect(page.css('#partNumbers .hist_number-field input[type=text]').map { |field| field['value'] }.compact.first(4)).to eq(%w[77 2018 78 2020])
      expect(page.css('#partNumbers div[aria-hidden]').size).to eq(2)
      expect(page.css('#partNumbers a[title="Zeile entfernen"]')).not_to be_empty
    end

    it 'keeps note and attachments in the side column of the form' do
      expect(form.css('#partForm .part-form-body > .part-form-side > section').map { |section| section['id'] }).to eq(%w[partNote attachmentFields])
    end

    it 'offers the same fields for every category' do
      names = ->(page) { page.css('#partForm [name]').map { |field| field['name'] } }
      expect(names[form(part_newpartgroup_path(series))]).to eq(names[form(part_newpartgroup_path(parts))])
    end

    it 'keeps the input after an error' do
      save(color2: 'red', own_inlay: '1', inlay: 'blister', own_measures: '1', weight: '-1', note_attributes: { body: 'Typed' }, part_group_attributes: { id: group.id, english_title: 'Sun' })
      expect(response).to have_http_status(:unprocessable_entity)
      page = Nokogiri::HTML(response.body)
      expect(page.at_css('#part_note_body').text.strip).to eq('Typed')
      expect(own_field(page, 'inlay').at_css('[selected]')['value']).to eq('blister')
      expect(own_field(page, 'weight')['value']).to eq('-1.0')
      expect(page.at_css('[name="part[part_group_attributes][english_title]"]')['value']).to eq('Sun')
      expect(page.css('.compare-own .text-danger').size).to eq(1)
    end
  end

  describe 'own values' do
    let!(:other) { Part.create!(part_group: group, color1: :red) }

    before { group.update!(english_title: 'Sun', weight: 226, length: 400, inlay: 'tray') }

    def delivered(item)
      json(part_path(item, format: :json)).values_at('english_title', 'weight', 'length', 'inlay')
    end

    it 'replace the shared ones for this article only, blank means unknown' do
      save(own_english_title: '1', english_title: ' Moon ', own_measures: '1', weight: '300', length: '', own_inlay: '1', inlay: '')
      expect(delivered(part)).to eq(['Moon', 300.0, nil, nil])
      expect(delivered(other)).to eq(['Sun', 226.0, 400.0, 'tray'])
      expect(json(part_path(part, format: :json))['part_group'].values_at('weight', 'inlay')).to eq([226.0, 'tray'])
      page = html(part_path(part))
      expect(page.at_css('.master-data-main').text).to include('Moon')
      expect(page.at_css('#masterData').text).to include('300')
      expect(page.at_css('#masterData').text).not_to include('226', '400', 'Innenverpackung')
    end

    it 'are dropped when the article follows its group again' do
      save(alternative_title: 'Own', own_measures: '1', weight: '300')
      expect(part.reload.title).to start_with('Own')
      save(alternative_title: '', own_measures: '0')
      expect(part.reload).to have_attributes(weight: nil, alternative_title: nil)
      expect(part.title).to start_with('Solar')
      expect(delivered(part)).to eq(['Sun', 226.0, 400.0, 'tray'])
    end

    it 'are used for search, sorting and in a parts list' do
      part.update!(own_english_title: true, english_title: 'Moon', own_measures: true, weight: 100)
      ids = ->(query) { json(parts_path(format: :json, **query))['content'].map { |row| row['id'] } }
      columns = '["part_group.title"]'
      expect(ids[{ searchtext: 'moon', searchcolums: columns }]).to eq([part.id])
      expect(ids[{ searchtext: 'sun', searchcolums: columns }]).to eq([other.id])
      expect(ids[{ sortBy: 'weight', sortAsc: 'true' }]).to eq([part.id, other.id])
      expect(ids[{ sortBy: 'weight', sortAsc: 'false' }]).to eq([other.id, part.id])
      kit = Part.create!(part_group: PartGroup.create!(category: series, title: 'Kit'))
      [part, other].each { |item| kit.part_list.create!(item: item, amount: 2) }
      expect(json(part_partlist_path(kit, format: :json)).map { |row| row['weight'] }).to contain_exactly(100.0, 226.0)
    end
  end

  describe 'English name' do
    before { save(part_group_attributes: { id: group.id, english_title: ' Sun set ' }) }

    it 'is shown, delivered and found' do
      other = Part.create!(part_group: PartGroup.create!(category: series, title: 'Motor'))
      expect(html(part_path(part)).at_css('.master-data-main').text).to include('Sun set')
      expect(json(part_path(part, format: :json)).dig('part_group', 'english_title')).to eq('Sun set')
      ids = ->(term) { json(parts_path(format: :json, searchtext: term, searchcolums: '["part_group.title"]'))['content'].map { |row| row['id'] } }
      expect(ids['"sun set"']).to eq([part.id])
      expect(ids['-sun']).to eq([other.id])
    end

    it 'does not block restoring a version that predates the field' do
      snapshot = part.snapshots.last
      snapshot.snapshot_items.each do |item|
        item.update_columns(object: item.object.except('english_title', 'inlay', *Part::MEASURES.select { item.item_type == 'Part' }, *Part::OWN_VALUES.keys))
      end
      part.update!(remarks: 'Later', own_inlay: true, inlay: 'tray')
      PartSnapshotRestore.new(part, snapshot.reload).call
      expect(part.reload).to have_attributes(remarks: nil, inlay: 'tray')
      expect(group.reload.english_title).to eq('Sun set')
    end

    it 'restores another English name of an article without other variants' do
      snapshot = part.snapshots.last
      group.update!(english_title: 'Other')
      PartSnapshotRestore.new(part, snapshot).call
      expect(group.reload.english_title).to eq('Sun set')
    end

    it 'still refuses a version with another English name shared with other variants' do
      snapshot = part.snapshots.last
      Part.create!(part_group: group, color1: :red)
      group.update!(english_title: 'Other')
      expect { PartSnapshotRestore.new(part, snapshot).call }.to raise_error(PartSnapshotRestore::Conflict)
    end

    it 'stays with the article in another group, like other known values' do
      group.update!(weight: 226, inlay: 'tray')
      target = PartGroup.create!(category: series, title: 'Target', weight: 100, inlay: 'tray')
      patch part_movegroup_path(part), params: { part: { part_group_id: target.id, copy_remarks: '1' } }
      expect(part.reload).to have_attributes(part_group: target, remarks: 'Shared', own_english_title: true, english_title: 'Sun set', own_measures: true, weight: 226.0, own_inlay: false, inlay: nil)
    end
  end

  describe 'inlay' do
    it 'is stored, shown and delivered, blank means unknown' do
      inlay = ->(value) { save(part_group_attributes: { id: group.id, inlay: value }) }
      inlay['tray']
      expect(html(part_path(part)).at_css('#masterData').text).to include('Innenverpackung (Inlay)', 'Wanne')
      expect(json(part_path(part, format: :json))['inlay']).to eq('tray')
      inlay['']
      expect(group.reload.inlay).to be_nil
      expect(html(part_path(part)).at_css('#masterData').text).not_to include('Inlay')
      inlay['gold']
      expect(response).to have_http_status(:unprocessable_entity)
      save(own_inlay: '1', inlay: 'gold')
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'internal note' do
    it 'is stored without touching the article or its versions' do
      before = part.reload.updated_at
      save(note_attributes: { body: 'Secret {{ 1 }} <b>' })
      expect(part.reload.updated_at).to eq(before)
      expect(part.snapshots.last.snapshot_items.map { |item| item.object.to_json }.join).not_to include('Secret')
      note = html(part_path(part)).at_css('#partNote')
      expect(note.text).to include('Secret {{ 1 }} <b>')
      expect(note.key?('v-pre')).to be(true)
      save(note_attributes: { body: ' ' })
      expect(html(part_path(part)).at_css('#partNote')).to be_nil
    end

    it 'creates no empty notes' do
      expect { save(note_attributes: { body: '' }) }.not_to change(PartNote, :count)
    end

    it 'never reaches visitors or other users' do
      PartNote.create!(part: part, body: 'Secret')
      part.create_snapshot!
      [nil, User.create!(username: 'form_reader', group: :user)].each do |visitor|
        allow_any_instance_of(PartsController).to receive(:get_user).and_return(visitor)
        [part_path(part), part_path(part, format: :json), parts_path(format: :json), parts_path(format: :json, searchtext: 'secret'),
         new_part_path(id: part.id), part_overlay_path(part), part_path(part, accordion: 'history'),
         "/parts/#{part.id}/showhist/0", part_variants_path(part, format: :json)].each do |path|
          get path
          expect(response.body).not_to include('Secret'), path
          expect(response.body).not_to include('partNote'), path
        end
        save(note_attributes: { body: 'Changed' })
      end
      expect(part.note.reload.body).to eq('Secret')
    end

    it 'is not copied to a new variant and goes with the article' do
      PartNote.create!(part: part, body: 'Secret')
      expect(form(new_part_path(id: part.id)).at_css('#part_note_body').text.strip).to eq('')
      part.reload.destroy
      expect(PartNote.count).to eq(0)
    end

    it 'can be entered for a new article' do
      post parts_path, params: { part: { note_attributes: { body: 'New' }, part_group_attributes: { inlay: 'none', category_id: series.id, title: 'Fresh', english_title: 'Fresh kit' } } }
      created = Part.order(:id).last
      expect([created.note.body, created.effective(:inlay), created.part_group.english_title]).to eq(['New', 'none', 'Fresh kit'])
    end
  end
end
