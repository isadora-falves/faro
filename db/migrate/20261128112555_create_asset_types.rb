class CreateAssetTypes < ActiveRecord::Migration[7.1]
  def change
    create_table :asset_types do |t|
      t.string :name, null: false
      t.text :description

      t.timestamps
    end
    add_index :asset_types, :name, unique: true
  end
end
