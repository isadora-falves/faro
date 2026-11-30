class Asset < ApplicationRecord
  belongs_to :organization
  belongs_to :asset_type
  belongs_to :owner, class_name: "User", optional: true
  has_many :risks, dependent: :restrict_with_error

  enum :criticality, { low: 0, medium: 1, high: 2 }, validate: true

  validates :name, presence: true

  has_paper_trail

  def self.ransackable_attributes(_auth_object = nil)
    %w[name criticality]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[asset_type]
  end
end
