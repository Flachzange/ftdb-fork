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
    it 'separates shared fields from those of the article and links the other variants' do
      other = Part.create!(part_group: group, color1: :red, hist_numbers_attributes: [{ number: '55', year: 2013 }])
      page = form
      expect(page.at_css('#sharedFields h2').text).to include('alle 2 Varianten')
      link = page.at_css('#sharedFields .card-header a')
      expect([link['href'], link.text]).to eq([part_path(other), '55 rot (2013)'])
      names = ->(id) { page.css("#{id} [name]").map { |field| field['name'] } }
      expect(names['#sharedFields']).to all(start_with('part[part_group_attributes]'))
      expect(names['#ownFields'].grep(/part_group/)).to be_empty
    end

    it 'offers the kit fields below the kit category, also for a new kit' do
      [edit_part_path(part), part_newpartgroup_path(series)].each do |path|
        page = form(path)
        expect(page.css('[data-kit-field][hidden]')).to be_empty
        expect(page.css('details[data-open-for-kit][open]').size).to eq(2)
        expect(page.at_css('#rareFields').key?('open')).to be(false)
      end
      page = form(part_newpartgroup_path(parts))
      expect(page.css('[data-kit-field][hidden]').size).to eq(2)
      expect(page.css('details[data-open-for-kit][open]')).to be_empty
      expect(page.at_css('#rareFields').key?('open')).to be(true)
    end

    it 'never hides a filled field' do
      kit = part
      group.update!(category: parts)
      kit.update!(inlay: 'tray', model_count: 0, alternative_title: 'Own')
      kit.part_list.create!(item: Part.create!(part_group: PartGroup.create!(category: parts, title: 'Block')), amount: 2)
      page = form
      expect(page.css('[data-kit-field][hidden]')).to be_empty
      expect(page.at_css('#ownTitle').key?('open')).to be(true)
      expect(page.css('details[data-open-for-kit]').last.key?('open')).to be(true)
      group.update!(category: series)
      kit.update!(color1: :red)
      expect(form.at_css('#rareFields').key?('open')).to be(true)
    end

    it 'shows every field without a kit category' do
      kits.update!(title: 'Kits')
      expect(form.css('[data-kit-field][hidden]')).to be_empty
    end

    it 'keeps the input after an error' do
      save(color2: 'red', inlay: 'blister', note_attributes: { body: 'Typed' }, part_group_attributes: { id: group.id, english_title: 'Sun' })
      expect(response).to have_http_status(:unprocessable_entity)
      page = Nokogiri::HTML(response.body)
      expect(page.at_css('#part_note_body').text.strip).to eq('Typed')
      expect(page.at_css('#part_inlay option[selected]')['value']).to eq('blister')
      expect(page.at_css('[name="part[part_group_attributes][english_title]"]')['value']).to eq('Sun')
      expect(page.at_css('#rareFields').key?('open')).to be(true)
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
        item.update_columns(object: item.object.except('english_title', 'inlay'))
      end
      part.update!(remarks: 'Later', inlay: 'tray')
      PartSnapshotRestore.new(part, snapshot.reload).call
      expect(part.reload).to have_attributes(remarks: nil, inlay: 'tray')
      expect(group.reload.english_title).to eq('Sun set')
    end

    it 'still refuses a version with another English name' do
      snapshot = part.snapshots.last
      group.update!(english_title: 'Other')
      expect { PartSnapshotRestore.new(part, snapshot).call }.to raise_error(PartSnapshotRestore::Conflict)
    end

    it 'survives a move to another group' do
      target = PartGroup.create!(category: series, title: 'Target')
      patch part_movegroup_path(part), params: { part: { part_group_id: target.id, copy_remarks: '1' } }
      expect(part.reload.part_group).to eq(target)
      expect(part.remarks).to eq("#{I18n.t('part.english_title')}: Sun set\n\nShared")
    end
  end

  describe 'inlay' do
    it 'is stored, shown and delivered, blank means unknown' do
      save(inlay: 'tray')
      expect(html(part_path(part)).at_css('#masterData').text).to include('Inlay', 'Wanne')
      expect(json(part_path(part, format: :json))['inlay']).to eq('tray')
      save(inlay: '')
      expect(part.reload.inlay).to be_nil
      expect(html(part_path(part)).at_css('#masterData').text).not_to include('Inlay')
      save(inlay: 'gold')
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
      post parts_path, params: { part: { inlay: 'none', note_attributes: { body: 'New' }, part_group_attributes: { category_id: series.id, title: 'Fresh', english_title: 'Fresh kit' } } }
      created = Part.order(:id).last
      expect([created.note.body, created.inlay, created.part_group.english_title]).to eq(['New', 'none', 'Fresh kit'])
    end
  end
end
