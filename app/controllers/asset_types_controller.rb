class AssetTypesController < ApplicationController
  def create
    asset_type = AssetType.new(asset_type_params)
    authorize asset_type
    save_and_redirect(asset_type, "Tipo de activo creado.")
  end

  def update
    asset_type = AssetType.find(params[:id])
    authorize asset_type
    asset_type.assign_attributes(asset_type_params)
    save_and_redirect(asset_type, "Tipo de activo actualizado.")
  end

  def destroy
    asset_type = AssetType.find(params[:id])
    authorize asset_type
    if asset_type.destroy
      redirect_to activos_path(anchor: "tipos"), notice: "Tipo de activo eliminado."
    else
      redirect_to activos_path(anchor: "tipos"),
                  alert: "No se puede eliminar «#{asset_type.name}»: tiene activos asociados."
    end
  end

  private

  def save_and_redirect(asset_type, notice)
    if asset_type.save
      redirect_to activos_path(anchor: "tipos"), notice: notice
    else
      redirect_to activos_path(anchor: "tipos"), alert: asset_type.errors.full_messages.to_sentence
    end
  end

  def asset_type_params
    params.require(:asset_type).permit(:name, :description)
  end
end
