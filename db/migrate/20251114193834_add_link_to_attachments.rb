class AddLinkToAttachments < ActiveRecord::Migration[7.2]
  def change
    add_column :attachments, :link, :string
  end
end
