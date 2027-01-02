require 'rails_helper'

RSpec.describe 'Variant names and group moves', type: :request do
  let(:category) { Category.create!(title: 'Kits') }
  let(:source) { PartGroup.create!(category: category, title: 'Original', remarks: 'Source note') }
  let(:target) { PartGroup.create!(category: category, title: 'Family', remarks: 'Shared') }
  let(:part) { Part.create!(part_group: source, remarks: 'Personal') }
  let(:editor) { User.create!(username: 'variant_editor', group: :editor) }

  before { allow_any_instance_of(PartsController).to receive(:get_user).and_return(editor) }

  def move(copy: '1')
    patch part_movegroup_path(part), params: { part: { part_group_id: target.id, copy_remarks: copy } }
  end

  it 'shows the group description before the article description without headings on the article page' do
    get part_path(part)
    expect(response).to have_http_status(:ok)
    expect(response.body).to match(/formatMarkdown\('Source note'\).*formatMarkdown\('Personal'\)/m)
    expect(response.body).not_to include(I18n.t('part.remarks'))
    expect(response.body).not_to include(I18n.t('part_group.remarks'))
  end

  it 'preserves the original name and puts the group note first when removing the last source member' do
    other = Part.create!(part_group: target)
    get part_movegroup_path(part)
    expect(response.body).to include('part[copy_remarks]')
    move
    expect(response).to redirect_to(part_path(part))
    expect(part.reload.part_group).to eq(target)
    expect(part.alternative_title).to eq('Original')
    expect(part.remarks).to eq("Source note\n\nPersonal")
    expect(PartGroup.exists?(source.id)).to be(false)
    expect(other.reload.title).to eq('Family')
    expect(target.reload.remarks).to eq('Shared')
    expect(part.snapshots.count).to eq(1)
  end

  it 'lists every variant group once and marks the current one' do
    { 2011 => 'Edition', 2015 => nil }.each do |year, name|
      Part.create!(part_group: target, alternative_title: name, hist_numbers_attributes: [{ number: '511932', year: year }])
    end
    Part.create!(part_group: source, color1: :red)
    single = Part.create!(part_group: PartGroup.create!(category: category, title: 'Single'), color1: :blue)
    Part.create!(part_group: PartGroup.create!(category: Category.create!(title: 'Other'), title: 'Elsewhere'))
    get part_movegroup_path(part)
    options = Nokogiri::HTML(response.body).css('select[name="part[part_group_id]"] option')
    expect(options.map { |option| [option.text, option['value'].to_i] }).to eq([
      ['Family', target.id],
      ['Original (aktuelle Gruppe)', source.id],
      ['Single', single.part_group_id],
      ['Neue Variantengruppe', 0]
    ])
    expect(options.select { |option| option['selected'] }.map { |option| option['value'].to_i }).to eq([source.id])
  end

  it 'keeps explicit names and respects the opt-out' do
    part.update!(alternative_title: 'Edition')
    move(copy: '0')
    expect(part.reload.part_group).to eq(target)
    expect(part.title).to eq('Edition')
    expect(part.remarks).to eq('Personal')
  end

  it 'does not duplicate a previously copied paragraph' do
    part.update!(remarks: "Personal\n\nSource note")
    move
    expect(part.reload.part_group).to eq(target)
    expect(part.remarks).to eq("Personal\n\nSource note")
  end

  it 'rolls back a collision without deleting the source or adding a snapshot' do
    Part.create!(part_group: target, alternative_title: 'Original')
    move
    expect(response.status).to eq(422)
    expect(part.reload.part_group).to eq(source)
    expect(part.alternative_title).to be_nil
    expect(part.remarks).to eq('Personal')
    expect(source.reload.remarks).to eq('Source note')
    expect(part.snapshots.count).to eq(0)
  end

  it 'keeps the chosen group and the cleared checkbox after an error' do
    Part.create!(part_group: target, alternative_title: 'Original')
    form = -> { Nokogiri::HTML(response.body) }
    get part_movegroup_path(part)
    expect(form.call.css('input[name="part[copy_remarks]"]').map { |input| [input['type'], input['value']] }).to eq([%w[hidden 0], %w[checkbox 1]])
    %w[0 1].each do |copy|
      move(copy: copy)
      expect(response.status).to eq(422)
      expect(form.call.at_css('#part_copy_remarks')['checked'].present?).to eq(copy == '1')
      expect(form.call.css('#part_part_group_id option[selected]').map { |option| option['value'].to_i }).to eq([target.id])
    end
  end

  it 'restores the deleted group and the original article if the snapshot fails' do
    allow(part).to receive(:create_snapshot!).and_raise(ActiveRecord::RecordInvalid.new(part))
    expect {
      PartGroupMove.call(part, target_id: target.id, copy_remarks: true, user: editor)
    }.to raise_error(ActiveRecord::RecordInvalid)
    expect(source.reload.remarks).to eq('Source note')
    expect(part.reload.part_group).to eq(source)
    expect(part.alternative_title).to be_nil
    expect(part.remarks).to eq('Personal')
  end

  it 'sorts the paginated list by the displayed name' do
    other = Part.create!(part_group: target)
    part.update!(alternative_title: 'Edition')
    get '/parts.json', params: { sortBy: 'base_title', size: 10, page: 1 }
    expect(response.parsed_body.fetch('content').pluck('id')).to eq([part.id, other.id])
  end

  it 'finds both names through the name column while retaining the API group name' do
    part.update!(alternative_title: 'Edition')
    %w[Edition Original].each do |term|
      get '/parts.json', params: { searchtext: term, searchcolums: ['part_group.title'].to_json }
      row = response.parsed_body.fetch('content').first
      expect(row.fetch('base_title')).to eq('Edition')
      expect(row.fetch('part_group').fetch('title')).to eq('Original')
    end
    get '/parts.json', params: { filters: { 'part_group.title' => 'edit' }.to_json }
    expect(response.parsed_body.fetch('content').pluck('id')).to include(part.id)
  end
end
