class SessionsController < ApplicationController
  rate_limit to: 10, within: 5.minutes, only: :create, with: -> {
    Rails.logger.warn("Local login throttled ip=#{request.remote_ip}")
    head :too_many_requests
  }

  # A login page left open outlives its session. Offer a fresh form instead of
  # the 422 page. The rejected request never signs anyone in.
  rescue_from ActionController::InvalidAuthenticityToken do |error|
    raise error unless action_name == "create"

    flash[:warning] = t("local_auth.stale_form")
    redirect_to FtdbAuth.login_url(params[:return_to]), status: :see_other
  end

  before_action :signed_in_user?, only: :destroy
  before_action(only: [:new, :create]) { @return_to = FtdbAuth.return_path(params[:return_to]) }

  def new
    return unless @user

    # Already signed in, for example in another window. Drop the stale form hint.
    flash.discard
    redirect_to @return_to || root_path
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
