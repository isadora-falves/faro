class UnifiedControl < ApplicationRecord
  has_many :control_requirement_links, dependent: :destroy
  has_many :framework_requirements, through: :control_requirement_links
  has_many :risk_controls, dependent: :restrict_with_error
  has_many :risks, through: :risk_controls

  enum :control_type, { preventive: 0, detective: 1, corrective: 2, recovery: 3, directive: 4 }, validate: true

  validates :code, presence: true, uniqueness: true
  validates :title, presence: true
  validates :description, presence: true
end
