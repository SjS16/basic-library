class RegistrationsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_url, alert: "Try again later." }

  def new
    # A signed-in account following an invite link joins the
    # link's library on the spot.
    if current_user && (library = InviteLink.library_for_token(params[:invite]))
      current_user.activate_membership!(library: library, notify_owner: true)
      redirect_to root_path, notice: "You have been added to #{library.name}. Welcome!"
      return
    end

    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      # Signing up through a library's invite link grants
      # membership of that library immediately; without it,
      # membership is granted separately.
      if (library = InviteLink.library_for_token(params[:invite_token]))
        @user.activate_membership!(library: library, notify_owner: true)
      end
      start_new_session_for(@user)
      redirect_to root_path, notice: "Welcome! Your account is ready."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(:name, :email_address, :password, :password_confirmation)
  end
end
