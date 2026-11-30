class AddDirectionAndCoverageToNormativeCatalog < ActiveRecord::Migration[7.1]
  def change
    # Qué marco exige más en cada correspondencia (ver RequirementCrosswalk)
    add_column :requirement_crosswalks, :direction, :integer, null: false, default: 0
    # Si el control cubre el requisito total o parcialmente
    add_column :control_requirement_links, :coverage, :integer, null: false, default: 0
  end
end
