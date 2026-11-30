require "csv"

# La amenaza pasa de texto libre a catálogo (db/seed_data/threats.csv). El texto
# anterior se conserva como «Escenario de la amenaza» y cada riesgo existente se
# asocia a la amenaza del catálogo que corresponde a ese texto.
class CreateThreats < ActiveRecord::Migration[7.1]
  ORIGINS = { "natural" => 0, "industrial" => 1, "error" => 2, "attack" => 3 }.freeze
  FALLBACK = "Otra (revisar)".freeze

  # Primera regla que coincide con el texto anterior (el orden importa)
  MATCHERS = [
    [/ex-?empleado|no revocad|acceso no autorizado/i, "Acceso no autorizado"],
    [/phishing|ingenier[ií]a social/i, "Phishing e ingeniería social"],
    [/ransomware|malware|software (malicioso|dañino)/i, "Ransomware y software malicioso"],
    [/\bdns\b|dominio/i, "Secuestro de dominio/DNS"],
    [/credencial|robo de cuenta/i, "Robo de credenciales/cuentas"],
    [/proveedor|interrupci[oó]n|ca[ií]da/i, "Caída de proveedor TIC"],
    [/inyecci[oó]n|vulnerabilidad|exploit/i, "Explotación de vulnerabilidades de software"],
    [/corrupci[oó]n|copias? de seguridad|backup|p[eé]rdida de (datos|informaci[oó]n)/i,
     "Pérdida o corrupción de información"],
    [/fuga|exposici[oó]n de datos/i, "Fuga de datos"],
    [/privilegio/i, "Abuso de privilegios"],
    [/denegaci[oó]n|ddos/i, "Denegación de servicio"],
    [/robo de equipo|p[eé]rdida de equipo/i, "Robo o pérdida de equipos"],
    [/error/i, "Error humano"]
  ].freeze

  def self.match(text)
    MATCHERS.find { |regex, _| text.to_s.match?(regex) }&.last || FALLBACK
  end

  def up
    create_table :threats do |t|
      t.string :name, null: false
      t.integer :origin, null: false
      t.string :reference
      t.text :description
      t.timestamps
    end
    add_index :threats, :name, unique: true

    CSV.foreach(Rails.root.join("db/seed_data/threats.csv"), headers: true) do |row|
      execute <<~SQL.squish
        INSERT INTO threats (name, origin, reference, description, created_at, updated_at)
        VALUES (#{quote(row['name'])}, #{ORIGINS.fetch(row['origin'])}, #{quote(row['reference'])},
                #{quote(row['description'])}, NOW(), NOW())
      SQL
    end

    rename_column :risks, :threat, :threat_scenario
    change_column_null :risks, :threat_scenario, true
    add_reference :risks, :threat, foreign_key: true

    threat_ids = select_rows("SELECT name, id FROM threats").to_h
    select_rows("SELECT id, threat_scenario FROM risks").each do |risk_id, scenario|
      execute "UPDATE risks SET threat_id = #{Integer(threat_ids.fetch(self.class.match(scenario)))} " \
              "WHERE id = #{Integer(risk_id)}"
    end
    change_column_null :risks, :threat_id, false
  end

  def down
    remove_reference :risks, :threat, foreign_key: true
    execute "UPDATE risks SET threat_scenario = '' WHERE threat_scenario IS NULL"
    change_column_null :risks, :threat_scenario, false
    rename_column :risks, :threat_scenario, :threat
    drop_table :threats
  end

  private

  def quote(value) = connection.quote(value)
end
