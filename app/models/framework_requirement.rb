class FrameworkRequirement < ApplicationRecord
  belongs_to :framework
  has_many :control_requirement_links, dependent: :destroy
  has_many :unified_controls, through: :control_requirement_links

  has_many :crosswalks_as_a, class_name: "RequirementCrosswalk",
           foreign_key: :requirement_a_id, dependent: :destroy
  has_many :crosswalks_as_b, class_name: "RequirementCrosswalk",
           foreign_key: :requirement_b_id, dependent: :destroy

  validates :code, presence: true, uniqueness: { scope: :framework_id }
  validates :title, presence: true
  validates :summary, presence: true

  def crosswalks
    RequirementCrosswalk.where(requirement_a_id: id).or(
      RequirementCrosswalk.where(requirement_b_id: id)
    )
  end
end
