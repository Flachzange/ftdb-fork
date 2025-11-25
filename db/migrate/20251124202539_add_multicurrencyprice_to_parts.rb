class AddMulticurrencypriceToParts < ActiveRecord::Migration[7.2]
  def change
    add_monetize :parts, :price, amount: { null: true, default: nil }, currency: { null: true, default: nil }
    add_column :parts, :base_price, :decimal, precision: 30, scale: 10
  end
end
