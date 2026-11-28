class CreateAssets < ActiveRecord::Migration[7.1]
  def change
    create_table :assets do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :asset_type, null: false, foreign_key: true
      t.references :owner, null: true, foreign_key: { to_table: :users }
      t.string :name, null: false
      t.text :description
      t.integer :criticality, null: false, default: 1

      t.timestamps
    end
  end
end
