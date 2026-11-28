class CreateVulnerabilities < ActiveRecord::Migration[7.1]
  def change
    create_table :vulnerabilities do |t|
      t.string :cve_id
      t.string :title, null: false
      t.text :description, null: false
      t.string :source, null: false, default: "NVD" # "NVD" ou "Interno" (vulnerabilidad de proceso, no CVE)
      t.decimal :cvss_score, precision: 3, scale: 1
      t.integer :severity, null: false, default: 0
      t.date :published_on
      t.string :reference_url

      t.timestamps
    end
    add_index :vulnerabilities, :cve_id, unique: true
  end
end
