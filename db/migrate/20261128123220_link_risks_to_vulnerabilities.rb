class LinkRisksToVulnerabilities < ActiveRecord::Migration[7.1]
  def change
    add_reference :risks, :vulnerability, foreign_key: true
    remove_column :risks, :vulnerability, :text
  end
end
