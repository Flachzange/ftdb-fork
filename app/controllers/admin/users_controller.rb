class Admin::UsersController < ApplicationController
  before_action :signed_in_admin?

  def index
    @accounts = User.local_accounts.order(:username)
  end

  def new
    @account = User.local_accounts.new(group: :user)
  end

  def create
    persist(:new)
  end

  def edit
    @account = User.local_accounts.find(params[:id])
  end

  def update
    persist(:edit)
  end

  private

  def persist(view)
    attributes = params.require(:user).permit(:username, :email, :group, :disabled, :password, :password_confirmation)
    if attributes[:password].to_s.include?("\0") || attributes[:password].to_s.bytesize > 72
      attributes = attributes.except(:password, :password_confirmation)
      flash.now[:danger] = "Ungültiges Passwort."
    elsif attributes[:password].blank? && attributes[:password_confirmation].blank?
      attributes = attributes.except(:password, :password_confirmation)
    elsif attributes[:password].blank? || attributes[:password] != attributes[:password_confirmation]
      attributes = attributes.except(:password, :password_confirmation)
      flash.now[:danger] = "Passwörter stimmen nicht überein."
    end

    User.transaction do
      # Lock in a consistent order, including for two simultaneous demotions.
      admins = User.active_admins.order(:id).lock.to_a
      unless admins.any? { |u| u.id == @user.id && u.session_version == @user.session_version }
        head :forbidden
        next
      end
      @account = view == :new ? User.local_accounts.new : User.local_accounts.lock.find(params[:id])
      @account.assign_attributes(attributes)
      if admins.one? && admins.first.id == @account.id && (@account.disabled? || @account.group != :admin)
        flash.now[:danger] = "Der letzte aktive Administrator muss erhalten bleiben."
      end
      if flash[:danger].blank? && @account.save
        flash[:success] = "Konto gespeichert."
        if @account.id == @user.id && @account.session_version != @user.session_version
          reset_session
          redirect_to login_path, status: :see_other
        else
          redirect_to admin_users_path, status: :see_other
        end
      else
        render view, status: :unprocessable_entity
      end
    end
  rescue ActiveRecord::RecordNotUnique
    flash.now[:danger] = "Benutzername bereits vergeben."
    render view, status: :unprocessable_entity
  end
end
