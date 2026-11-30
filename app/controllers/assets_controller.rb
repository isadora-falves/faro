class AssetsController < ApplicationController
  before_action :set_asset, only: %i[edit update]

  def index
    authorize Asset
    @assets = Asset.where(organization: current_user.organization)
                   .includes(:asset_type, :owner).order(:name)
    @risk_counts = Risk.unarchived.where(asset: @assets).group(:asset_id).count
    @asset_types = AssetType.order(:name)
    @type_counts = Asset.group(:asset_type_id).count
  end

  def new
    @asset = Asset.new(criticality: :medium)
    authorize @asset
  end

  def create
    @asset = Asset.new(asset_params.merge(organization: current_user.organization))
    authorize @asset
    if @asset.save
      redirect_to activos_path, notice: "Activo creado."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize @asset
  end

  def update
    authorize @asset
    if @asset.update(asset_params)
      redirect_to activos_path, notice: "Activo actualizado."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_asset
    @asset = Asset.where(organization: current_user.organization).find(params[:id])
  end

  def asset_params
    params.require(:asset).permit(:name, :asset_type_id, :criticality, :owner_id, :description)
  end
end
