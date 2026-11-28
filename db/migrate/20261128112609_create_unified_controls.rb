class CreateUnifiedControls < ActiveRecord::Migration[7.1]
  def change
    create_table :unified_controls do |t|
      t.string :code, null: false
      t.string :title, null: false
      t.text :description, null: false
      t.string :domain
      t.integer :control_type, null: false, default: 0

      t.timestamps
    end
    add_index :unified_controls, :code, unique: true
  end
end
