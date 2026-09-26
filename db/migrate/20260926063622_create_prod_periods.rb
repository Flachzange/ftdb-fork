class CreateProdPeriods < ActiveRecord::Migration[7.2]
  def change
    create_table :prod_periods do |t|
      t.integer :part_id
      t.integer :from
      t.integer :until

      t.timestamps
    end
  end
end
