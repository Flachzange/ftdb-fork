require 'rails_helper'

RSpec.describe 'Instructions and enclosures of kits', type: :request do
  let(:category) { Category.create!(title: 'Documents') }
  let(:kit) { article('Kit', model_count: 3) }
  let(:manual_group) { PartGroup.create!(category: category, title: 'Manual') }
  let(:first) { revision(2015) }
  let(:second) { revision(2018) }
  let(:user) { User.create!(username: 'supplement_editor', group: :editor) }

  before { allow_any_instance_of(PartsController).to receive(:get_user) { user } }

  def article(title, **attrs)
    Part.create!(part_group: PartGroup.create!(category: category, title: title), **attrs)
  end

  def revision(year, **attrs)
    Part.create!(part_group: manual_group, hist_numbers_attributes: [{ number: '77', year: year }], **attrs)
  end

  def link(item, **attrs)
    PartSupplement.create!(part: kit, item: item, **attrs)
  end

  def save(part, attrs)
    patch part_path(part), params: { part: attrs }
  end

  def html
    Nokogiri::HTML(response.body)
  end

  it 'shows every revision, missing files and the online note, but no empty section' do
    Attachment.create!(part: first, title: 'Scan', link: 'https://example.test/a.pdf')
    second.update!(remarks: '{{ 1 + 1 }}')
    link(first, online_only: true)
    get part_path(kit)
    section = html.at_css('#supplementsShow')
    expect(section.css('tbody tr').map { |row| row.css('td')[2].text }).to eq(%w[2018 2015])
    expect(section.text).to include(I18n.t('supplement.no_pdf'), I18n.t('supplement.online_short'), '{{ 1 + 1 }}')
    expect(section.key?('v-pre')).to be(true)
    expect(section.css('a[href="https://example.test/a.pdf"]').size).to eq(1)
    expect(section.text).not_to include(I18n.t('supplement.others'))

    link(article('Poster'), kind: 'poster')
    get part_path(kit)
    expect(response.body).to include(I18n.t('supplement.others'))
    get part_path(second)
    expect(html.at_css('#collapse_belongs_to').text).to include('Kit')
  end

  it 'lists revisions compactly and shortens imported file titles' do
    Attachment.create!(part: second, title: '2012-01-14 23:06 - Manual A', link: 'https://example.test/a.pdf')
    Attachment.create!(part: second, title: 'Manual B', link: 'https://example.test/b.pdf')
    first.update!(language: :de, remarks: 'First print')
    link(second, kind: 'additional')
    get part_path(kit)
    newest, older = html.css('#supplementsShow tbody tr').to_a
    expect(newest.css('td').last.css('a').map { |a| a.text.strip }).to eq(['Manual A', 'Manual B'])
    expect(newest.at_css('td:last-child a')['title']).to eq('2012-01-14 23:06 - Manual A')
    expect(newest.text).to include('Manual', I18n.t('supplement.kinds.additional'))
    expect(older.text.squish).to include("#{I18n.t('supplement.revision')} 2015 deutsch · First print")
    expect(html.at_css('#supplementsShow thead').text).not_to include(I18n.t('part.image'))
  end

  it 'hides editing from guests and unrelated articles' do
    link(first)
    allow_any_instance_of(PartsController).to receive(:get_user).and_return(nil)
    get part_path(kit)
    expect(response.body).not_to include(I18n.t('supplement.assign'))
    get part_path(article('Brick'))
    expect(response.body).not_to include('supplementsShow')
    expect { save(kit, supplements_attributes: { '0' => { item_id: second.id, kind: 'poster' } }) }.not_to change(PartSupplement, :count)
    expect { post '/parts', params: { part: { part_group_attributes: { title: 'X', category_id: category.id } } }, headers: { 'Accept' => 'application/json' } }.not_to change(Part, :count)
  end

  it 'adds, changes and removes links from the kit without touching the article' do
    get edit_part_path(kit)
    expect(response).to have_http_status(:ok)
    save(kit, supplements_attributes: { '0' => { item_id: first.id, kind: 'additional', online_only: '1' }, '1' => { item_id: '', kind: 'instruction', online_only: '0' } })
    record = kit.supplements.reload.sole
    expect(record).to have_attributes(item_id: first.id, kind: 'additional', online_only: true)
    get edit_part_path(kit)
    expect(html.css('#supplements .list-group .supplement-field').size).to eq(1)
    save(kit, supplements_attributes: { '0' => { id: record.id, kind: 'poster', online_only: '0' } })
    expect(record.reload).to have_attributes(kind: 'poster', online_only: false)
    save(kit, supplements_attributes: { '0' => { id: record.id, _destroy: '1' } })
    expect(PartSupplement.count).to eq(0)
    expect(Part.exists?(first.id)).to be(true)
  end

  it 'limits the search to instruction categories with their subcategories' do
    get edit_part_path(kit)
    expect(html.at_css('#supplements')['data-categories']).to eq('')
    root = Category.create!(title: 'Anleitungen')
    child = Category.create!(title: 'Bauanleitungen alt', parent: root)
    sub = Category.create!(title: 'Statik', parent: root)
    inside = Part.create!(part_group: PartGroup.create!(category: sub, title: 'Hit'))
    article('Hit elsewhere')
    get edit_part_path(kit)
    expect(html.at_css('#supplements')['data-categories']).to eq(root.id.to_s)
    expect(html.at_css('#supplement_category option[selected]')['value']).to eq(root.id.to_s)
    get '/parts.json', params: { searchtext: 'hit', category: "#{child.id},#{root.id}" }
    expect(response.parsed_body['content'].map { |row| row['id'] }).to eq([inside.id])
    get '/parts.json', params: { searchtext: 'hit', category: '-1' }
    expect(response.parsed_body['content']).to eq([])
  end

  it 'edits links only from the kit' do
    link(first)
    get edit_part_path(first)
    expect(response.body).not_to include(I18n.t('supplement.belongs_to'))
    save(first, supplement_of_attributes: { '0' => { part_id: article('Other kit').id, kind: 'instruction' } })
    expect(PartSupplement.count).to eq(1)
  end

  it 'rejects duplicates, unknown kinds and self references with a visible form' do
    save(kit, supplements_attributes: { '0' => { item_id: first.id }, '1' => { item_id: first.id } })
    expect(response).to have_http_status(:unprocessable_entity)
    save(kit, supplements_attributes: { '0' => { item_id: first.id, kind: 'nonsense' } })
    expect(response).to have_http_status(:unprocessable_entity)
    save(kit, supplements_attributes: { '0' => { item_id: kit.id } })
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include(I18n.t('errors.messages.supplement_self'))
    expect(PartSupplement.count).to eq(0)
  end

  it 'creates an article with its PDF as JSON and leaves nothing behind on errors' do
    create = lambda do |title, year|
      file = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4\n%%EOF"), 'application/pdf', original_filename: 'm.pdf')
      post '/parts', headers: { 'Accept' => 'application/json' }, params: { part: {
        language: 'de', part_group_attributes: { title: title, category_id: category.id },
        hist_numbers_attributes: { '0' => { number: '5', year: year } }, attachments_attributes: { '0' => { title: title, file: file } }
      } }
    end
    create.call('New manual', '2019')
    expect(response).to have_http_status(:created)
    part = Part.find(response.parsed_body['id'])
    expect(part.attachments.sole.pdf?).to be(true)
    expect(part.snapshots.count).to eq(1)
    expect { create.call('New manual', '2020') }.not_to change(PartGroup, :count)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['errors']).to eq(["#{I18n.t('part.title')}: #{I18n.t('errors.messages.taken')}"])
    expect { create.call('Other', '') }.not_to change(PartGroup, :count)
    expect(response.parsed_body['errors'].join).to include(I18n.t('part.year'))
  end

  it 'moves the link to another revision on deletion and protects the last one' do
    second
    link(first)
    delete part_path(first)
    expect(kit.supplements.reload.sole.item).to eq(second)
    delete part_path(second)
    expect(flash[:danger]).to eq(I18n.t('supplement.in_use'))
    expect(Part.exists?(second.id)).to be(true)
    delete part_path(kit)
    expect(Part.exists?(kit.id)).to be(false)
    expect(PartSupplement.count).to eq(0)
  end

  it 'keeps links when groups are merged and when one article leaves a group' do
    other = article('Manual, second print', color1: :red)
    link(other)
    PartGroupMove.call(other, target_id: first.part_group_id, copy_remarks: true, user: user)
    expect(kit.reload.supplement_groups.sole.last).to contain_exactly(first, other)
    PartGroupMove.call(other, target_id: 0, copy_remarks: false, user: user)
    expect(kit.reload.supplement_groups.sole.last).to eq([first])
  end

  it 'restores links with a version but keeps current ones for versions without links' do
    admin = User.create!(username: 'supplement_admin', group: :admin)
    allow_any_instance_of(PartsController).to receive(:get_user).and_return(admin)
    kit.create_snapshot!(user: admin)
    original = link(first, online_only: true)
    kit.reload.create_snapshot!(user: admin)
    original.destroy!
    link(second, kind: 'poster')
    get "/parts/#{kit.id}/showhist/1"
    expect(response.body).to include(I18n.t('supplement.online_badge'))
    get part_path(kit, accordion: 'history')
    expect(response).to have_http_status(:ok)
    delete "/parts/#{kit.id}/restore/1"
    expect(kit.reload.supplements.sole).to have_attributes(item_id: first.id, online_only: true)
    delete "/parts/#{kit.id}/restore/0"
    expect(kit.reload.supplements.count).to eq(1)
  end

  it 'copies links to a new variant of the kit' do
    link(first, kind: 'booklet')
    get "/parts/new", params: { id: kit.id }
    expect(html.at_css('#supplements .list-group option[selected][value="booklet"]')).to be_present
  end
end
