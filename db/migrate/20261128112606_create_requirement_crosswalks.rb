class CreateRequirementCrosswalks < ActiveRecord::Migration[7.1]
  def change
    create_table :requirement_crosswalks do |t|
      t.references :requirement_a, null: false, foreign_key: { to_table: :framework_requirements }
      t.references :requirement_b, null: false, foreign_key: { to_table: :framework_requirements }
      t.integer :equivalence_degree, null: false
      t.text :justification, null: false
      t.text :gap_notes

      t.timestamps
    end
  end
end
