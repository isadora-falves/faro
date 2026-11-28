class CreateRiskMethodologyParams < ActiveRecord::Migration[7.1]
  def change
    create_table :risk_methodology_params do |t|
      t.references :organization, null: false, foreign_key: true
      t.string :name, null: false, default: "default"
      t.jsonb :likelihood_scale, null: false, default: {}
      t.jsonb :impact_scale, null: false, default: {}
      t.jsonb :risk_level_thresholds, null: false, default: {}
      t.text :acceptance_criteria

      t.timestamps
    end
  end
end
