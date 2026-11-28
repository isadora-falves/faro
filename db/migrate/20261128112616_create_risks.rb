class CreateRisks < ActiveRecord::Migration[7.1]
  def change
    create_table :risks do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :asset, null: false, foreign_key: true
      t.string :risk_code, null: false

      t.integer :risk_category, null: false

      t.text :threat, null: false
      t.text :vulnerability, null: false
      t.string :title, null: false
      t.text :description, null: false

      t.references :risk_owner, null: false, foreign_key: { to_table: :users }

      # Evaluación inherente
      t.integer :inherent_likelihood, null: false
      t.integer :inherent_impact, null: false
      t.virtual :inherent_risk_score, type: :integer,
                as: "inherent_likelihood * inherent_impact", stored: true
      t.integer :inherent_risk_level
      t.text :inherent_rationale

      # Evaluación residual (após controles)
      t.integer :residual_likelihood
      t.integer :residual_impact
      t.virtual :residual_risk_score, type: :integer,
                as: "residual_likelihood * residual_impact", stored: true
      t.integer :residual_risk_level
      t.text :residual_rationale

      # Tratamiento
      t.integer :risk_treatment_strategy
      t.text :treatment_actions
      t.references :treatment_owner, foreign_key: { to_table: :users }
      t.date :treatment_deadline
      t.references :acceptance_owner, foreign_key: { to_table: :users }

      # Riesgo residual objetivo (planificado) — campo extra sugerido pelo enunciado
      t.integer :target_residual_likelihood
      t.integer :target_residual_impact
      t.virtual :target_residual_score, type: :integer,
                as: "target_residual_likelihood * target_residual_impact", stored: true

      # Status del riesgo/tratamiento
      t.integer :status, null: false, default: 0

      # Validación
      t.integer :validation_status, null: false, default: 0
      t.text :validation_evidence
      t.references :validated_by, foreign_key: { to_table: :users }
      t.datetime :validated_at

      # Seguimiento
      t.date :last_review_date
      t.date :next_review_date

      # Auditoria de autoria (complementa o PaperTrail)
      t.references :created_by, foreign_key: { to_table: :users }
      t.references :updated_by, foreign_key: { to_table: :users }

      t.timestamps
    end

    add_index :risks, :risk_code, unique: true
    add_index :risks, :risk_category
    add_index :risks, :status
  end
end
