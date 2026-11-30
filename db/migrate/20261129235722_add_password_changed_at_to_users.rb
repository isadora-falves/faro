class AddPasswordChangedAtToUsers < ActiveRecord::Migration[7.1]
  def up
    add_column :users, :password_changed_at, :datetime
    # Las cuentas existentes empiezan a contar desde hoy, no quedan caducadas de golpe
    execute "UPDATE users SET password_changed_at = CURRENT_TIMESTAMP"
  end

  def down
    remove_column :users, :password_changed_at
  end
end
