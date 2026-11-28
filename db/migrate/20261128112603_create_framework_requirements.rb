class CreateFrameworkRequirements < ActiveRecord::Migration[7.1]
  def change
    create_table :framework_requirements do |t|
      t.references :framework, null: false, foreign_key: true
      t.string :code, null: false
      t.string :title, null: false
      t.text :summary, null: false
      t.string :domain

      t.timestamps
    end
    add_index :framework_requirements, [:framework_id, :code], unique: true
  end
end
