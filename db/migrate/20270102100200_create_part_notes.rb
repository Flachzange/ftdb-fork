# A table of its own: columns of parts are copied into every saved version.
class CreatePartNotes < ActiveRecord::Migration[7.2]
	def change
		create_table :part_notes do |t|
			t.integer :part_id, null: false
			t.text :body
			t.timestamps
		end
		add_index :part_notes, :part_id, unique: true
		add_foreign_key :part_notes, :parts, on_delete: :cascade
	end
end
