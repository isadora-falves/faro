class CreateFrameworks < ActiveRecord::Migration[7.1]
  def change
    create_table :frameworks do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.string :version
      t.text :description
      t.string :official_source_url

      t.timestamps
    end
    add_index :frameworks, :code, unique: true
  end
end
