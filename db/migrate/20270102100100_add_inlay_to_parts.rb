class AddInlayToParts < ActiveRecord::Migration[7.2]
	def change
		add_column :parts, :inlay, :string
	end
end
