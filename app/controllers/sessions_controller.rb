class SessionsController < ApplicationController
  rate_limit to: 10, within: 5.minutes, only: :create, with: -> {
    Rails.logger.warn("Local login throttled ip=#{request.remote_ip}")
    head :too_many_requests
  }

  before_action :signed_in_user?, only: :destroy
  before_action(only: [:new, :create]) { @return_to = FtdbAuth.return_path(params[:return_to]) }

  def new
    redirect_to @return_to || root_path if @user
  end

  def create
    account = User.local_accounts.find_by(username: User.normalize_login(params[:username]))
    secret = params[:password].to_s
    if account&.password_digest?
      valid = secret.bytesize.between?(1, 72) && !secret.include?("\0") && account.authenticate(secret)
    else
      BCrypt::Password.create("dummy login")
    end
    unless valid && !account.disabled?
      Rails.logger.warn("Local login rejected ip=#{request.remote_ip}")
      flash.now[:danger] = t("local_auth.failed")
      return render :new, status: :unauthorized
    end

    # A concurrent reset must never upgrade an old password to a new session.
    version = account.session_version
    account.with_lock do
      if account.disabled? || version != account.session_version
        head :unauthorized
      else
        account.update!(last_login_at: Time.current)
        reset_session
        FtdbAuth::Local.start(session, account)
        redirect_to @return_to || root_path, status: :see_other
      end
    end
  end

  def destroy
    @user&.increment!(:session_version)
    reset_session
    response.set_header("Clear-Site-Data", '"cache", "storage"')
    redirect_to login_path, status: :see_other
  end
end
