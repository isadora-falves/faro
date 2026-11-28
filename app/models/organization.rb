class Organization < ApplicationRecord
  has_many :users, dependent: :nullify
  has_many :assets, dependent: :destroy
  has_many :risks, dependent: :destroy
  has_many :risk_methodology_params, dependent: :destroy

  validates :name, presence: true
end
