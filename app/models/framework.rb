class Framework < ApplicationRecord
  has_many :framework_requirements, dependent: :destroy

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
end
