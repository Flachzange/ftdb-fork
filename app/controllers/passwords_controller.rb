class PasswordsController < ApplicationController
  before_action :signed_in_user?
  rate_limit to: 8, within: 5.minutes, only: :update

  def edit
  end

  def update
    old = params[:current_password].to_s
    unless old.bytesize.between?(1, 72) && !old.include?("\0") && @user.authenticate(old)
      flash.now[:danger] = "Aktuelles Passwort ist falsch."
      return render :edit, status: :unprocessable_entity
    end
    version = @user.session_version
    @user.with_lock do
      if version != @user.session_version || @user.disabled?
        head :unauthorized
      elsif params[:password].blank? || params[:password].to_s.include?("\0") ||
            params[:password].to_s.bytesize > 72 || !@user.update(password: params[:password].to_s,
              password_confirmation: params[:password_confirmation].to_s)
        flash.now[:danger] = "Passwörter müssen übereinstimmen und mindestens 15 Zeichen bis maximal 72 Bytes lang sein."
        render :edit, status: :unprocessable_entity
      else
        reset_session
        flash[:success] = "Passwort geändert. Bitte erneut anmelden."
        redirect_to login_path, status: :see_other
      end
    end
  end
end
