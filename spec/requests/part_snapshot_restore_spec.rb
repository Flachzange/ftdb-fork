require 'rails_helper'

RSpec.describe 'Restoring a part snapshot', type: :request do
  let(:admin) { User.create!(username: 'restore_admin', group: :admin) }
  let(:category) { Category.create!(title: 'Components') }
  let(:old_group) { PartGroup.create!(category: category, title: 'Original', weight: 12, remarks: 'Old') }
  let(:current_group) { PartGroup.create!(category: category, title: 'Shared', weight: 35) }
  let(:part) { Part.create!(part_group: old_group, remarks: 'Before') }
  let(:sibling) { Part.create!(part_group: current_group, color1: :red) }

  before { allow_any_instance_of(PartsController).to receive(:get_user).and_return(admin) }

  def move_part
    part.create_snapshot!(user: admin)
    part.update!(part_group: current_group, remarks: 'After')
  end

  def restore
    delete "/parts/#{part.id}/restore/0"
  end

  it 'recreates the deleted parent without changing the new group, siblings, inventory or kit links' do
    stock = MyPart.create!(user: admin, part: sibling, count: 7)
    kit = Part.create!(part_group: current_group, color1: :green)
    entry = PartListEntry.create!(part: kit, item: sibling, amount: 3)
    move_part
    original = old_group.attributes.except('created_at', 'updated_at')
    old_group.destroy!
    unchanged = [current_group, sibling, kit, stock, entry].map { |record| record.reload.attributes }
    restore
    expect(response).to redirect_to(part_path(part))
    expect(part.reload.part_group.attributes.except('created_at', 'updated_at')).to eq(original)
    expect(part.remarks).to eq('Before')
    expect([current_group, sibling, kit, stock, entry].map { |record| record.reload.attributes }).to eq(unchanged)
  end

  it 'reuses the unchanged parent and removes only the abandoned empty group' do
    peer = Part.create!(part_group: old_group, color1: :red)
    move_part
    original = old_group.reload.attributes
    restore
    expect(part.reload.part_group_id).to eq(old_group.id)
    expect(peer.reload.part_group.attributes).to eq(original)
    expect(PartGroup.exists?(current_group.id)).to be(false)
  end

  it 'rejects changes to the earlier group without overwriting them' do
    move_part
    old_group.update!(weight: 99)
    restore
    expect(response).to redirect_to(part_path(part, accordion: 'history'))
    expect(flash[:danger]).to be_present
    expect(old_group.reload.weight).to eq(99)
    expect(part.reload.part_group).to eq(current_group)
    expect(part.remarks).to eq('After')
  end

  it 'restores the group values of an article without other variants' do
    part.create_snapshot!(user: admin)
    patch "/parts/#{part.id}", params: { part: { remarks: 'After', part_group_attributes: { id: old_group.id, title: 'Renamed', weight: 99, remarks: 'New' } } }
    expect(old_group.reload.title).to eq('Renamed')
    restore
    expect(response).to redirect_to(part_path(part))
    expect(old_group.reload).to have_attributes(title: 'Original', weight: 12, remarks: 'Old')
    expect(part.reload.remarks).to eq('Before')
  end

  it 'does not overwrite group values shared with other variants' do
    peer = Part.create!(part_group: old_group, color1: :red)
    part.create_snapshot!(user: admin)
    part.update!(remarks: 'After')
    old_group.update!(title: 'Renamed')
    restore
    expect(flash[:danger]).to be_present
    expect(peer.reload.part_group.title).to eq('Renamed')
    expect(part.reload.remarks).to eq('After')
  end

  it 'rejects a conflicting variant' do
    move_part
    replacement = Part.create!(part_group: old_group)
    restore
    expect(part.reload.part_group).to eq(current_group)
    expect(replacement.reload.part_group).to eq(old_group)
  end

  it 'allows identical features with different effective names' do
    part.update!(alternative_title: 'Edition')
    move_part
    part.update!(alternative_title: 'Later')
    peer = Part.create!(part_group: old_group)
    restore
    expect(part.reload.part_group).to eq(old_group)
    expect(part.base_title).to eq('Edition')
    expect(peer.reload.base_title).to eq('Original')
  end

  it 'rejects a saved explicit name that duplicates the group fallback' do
    part.update!(alternative_title: old_group.title)
    move_part
    peer = Part.create!(part_group: old_group)
    restore
    expect(flash[:danger]).to be_present
    expect(part.reload.part_group).to eq(current_group)
    expect(peer.reload.part_group).to eq(old_group)
  end

  it 'rejects a saved fallback that duplicates an explicit name' do
    move_part
    Part.create!(part_group: old_group, alternative_title: old_group.title)
    restore
    expect(flash[:danger]).to be_present
    expect(part.reload.part_group).to eq(current_group)
  end

  it 'clears later names when restoring snapshots created before alternative_title existed' do
    snapshot = part.create_snapshot!(user: admin)
    root = snapshot.snapshot_items.find_by!(item_type: 'Part')
    root.update!(object: root.object.except('alternative_title'))
    part.update!(alternative_title: 'Later')
    restore
    expect(part.reload.alternative_title).to be_nil
    expect(part.base_title).to eq(old_group.title)
    expect(root.reload.object).not_to have_key('alternative_title')
  end

  it 'rolls back a recreated parent when a historical child belongs to someone else' do
    number = PartHistNumber.create!(part: part, year: 1995, number: '12345')
    move_part
    old_group.destroy!
    number.update!(part: sibling)
    restore
    expect(flash[:danger]).to be_present
    expect(part.reload.part_group).to eq(current_group)
    expect(number.reload.part).to eq(sibling)
    expect(PartGroup.exists?(old_group.id)).to be(false)
  end

  it 'restores owned records in the same group and exposes the first snapshot' do
    entry = PartListEntry.create!(part: part, item: sibling, amount: 2)
    part.create_snapshot!(user: admin)
    entry.update!(amount: 5)
    get part_path(part, accordion: 'history')
    expect(response.body).to include("/parts/#{part.id}/showhist/0")
    restore
    expect(entry.reload.amount).to eq(2)
    expect(sibling.reload.part_group).to eq(current_group)
  end

  it 'keeps restore restricted to admins' do
    move_part
    admin.update!(group: :editor)
    restore
    expect(response.status).to be_in([401, 403])
    expect(part.reload.part_group).to eq(current_group)
  end
end
