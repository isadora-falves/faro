class CreateControlRequirementLinks < ActiveRecord::Migration[7.1]
  def change
    create_table :control_requirement_links do |t|
      t.references :unified_control, null: false, foreign_key: true
      t.references :framework_requirement, null: false, foreign_key: true
      t.text :coverage_note

      t.timestamps
    end
    add_index :control_requirement_links, [:unified_control_id, :framework_requirement_id],
              unique: true, name: "index_control_requirement_links_unique"
  end
end
