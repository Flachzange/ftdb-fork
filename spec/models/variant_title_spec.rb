require 'rails_helper'

RSpec.describe Part, type: :model do
  let(:group) { PartGroup.create!(title: 'Family', category: Category.create!(title: 'Kits')) }

  it 'uses the group as fallback and adds the suffix only once' do
    part = Part.create!(part_group: group, alternative_title: ' Edition ', color1: :red)
    expect(part.reload.title).to eq("Edition #{I18n.t(:red, scope: :colors)}")
    part.update!(alternative_title: '  ')
    expect(part.reload.alternative_title).to be_nil
    expect(part.base_title).to eq('Family')
  end

  it 'checks effective names within the same stored variant attributes' do
    Part.create!(part_group: group, color1: :blue, language: :de)
    attrs = { part_group: group, color1: :blue, language: :de }
    edition = Part.create!(**attrs, alternative_title: 'Edition')
    expect(Part.new(**attrs, alternative_title: 'Family')).not_to be_valid
    expect(Part.new(**attrs, alternative_title: 'Edition')).not_to be_valid
    expect(Part.new(**attrs, alternative_title: 'Edition', color1: :red)).to be_valid
    expect(edition.update(alternative_title: nil)).to be(false)
    expect(group.update(title: 'Edition')).to be(false)
  end
end
