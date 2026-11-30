# Cambio obligatorio de la contraseña caducada antes de usar el sistema
class PasswordExpirationsController < ApplicationController
  skip_before_action :require_password_change
  before_action :redirect_unless_expired

  def edit
    @user = current_user
  end

  def update
    @user = current_user
    if @user.update(params.require(:user).permit(:password, :password_confirmation))
      bypass_sign_in(@user) # el cambio de contraseña cerraría la sesión
      redirect_to root_path, notice: "Contraseña actualizada."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def redirect_unless_expired
    redirect_to root_path unless current_user.password_expired?
  end
end
