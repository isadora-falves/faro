class CreateRiskControls < ActiveRecord::Migration[7.1]
  def change
    create_table :risk_controls do |t|
      t.references :risk, null: false, foreign_key: true
      t.references :unified_control, null: false, foreign_key: true
      t.integer :effectiveness, null: false, default: 0
      t.integer :status, null: false, default: 0
      t.text :notes

      t.timestamps
    end
    add_index :risk_controls, [:risk_id, :unified_control_id], unique: true,
              name: "index_risk_controls_unique"
  end
end
