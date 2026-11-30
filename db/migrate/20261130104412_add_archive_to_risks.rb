class AddArchiveToRisks < ActiveRecord::Migration[7.1]
  # Los riesgos se archivan en lugar de eliminarse: quién, cuándo y por qué
  def change
    add_column :risks, :archived_at, :datetime
    add_reference :risks, :archived_by, foreign_key: { to_table: :users }
    add_column :risks, :archive_reason, :text
    add_index :risks, :archived_at
  end
end
