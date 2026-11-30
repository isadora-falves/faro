class AddRiskIdToVersions < ActiveRecord::Migration[7.1]
  # Riesgo al que pertenece cada versión de un control, para el Historial del
  # riesgo (también si el control ya se desasoció)
  def up
    add_column :versions, :risk_id, :bigint
    add_index :versions, :risk_id

    select_rows("SELECT id, object, object_changes FROM versions WHERE item_type = 'RiskControl'").each do |id, object, changes|
      risk_id = risk_id_from(changes) || risk_id_from(object)
      execute("UPDATE versions SET risk_id = #{Integer(risk_id)} WHERE id = #{Integer(id)}") if risk_id
    end
  end

  def down
    remove_index :versions, :risk_id
    remove_column :versions, :risk_id
  end

  private

  def risk_id_from(yaml)
    return if yaml.blank?

    value = PaperTrail.serializer.load(yaml)["risk_id"]
    value.is_a?(Array) ? value.compact.first : value
  rescue StandardError
    nil
  end
end
