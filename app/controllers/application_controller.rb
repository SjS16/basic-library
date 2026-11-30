class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :current_user, :owner?, :current_library, :accessible_libraries, :current_library_owner?

  private

  def current_user
    Current.session&.user
  end

  def owner?
    current_user&.owner? || false
  end

  # Phase 2 of multi-library: the library in play is resolved from
  # the signed-in account — a library the account picked with the
  # switcher first, then the library it owns, then the one its
  # member record belongs to. The default library remains the
  # fallback for signed-out pages and brand-new installs. While
  # only one library exists every path lands on the same record.
  def current_library
    @current_library ||=
      session_library ||
      current_user&.owned_library ||
      current_user&.borrower&.book_library ||
      BookLibrary.default_library
  end

  # The library the account chose with the switcher, kept in the
  # session. It only ever resolves inside the account's accessible
  # libraries, so a stale or tampered choice opens nothing.
  def session_library
    chosen_id = session[:library_id]
    return nil if chosen_id.blank?

    accessible_libraries.find_by(id: chosen_id)
  end

  # Every library the signed-in account may see. Record lookups
  # run through this so one library's contents never leak into
  # another library's pages.
  def accessible_libraries
    @accessible_libraries ||= current_user&.accessible_libraries || BookLibrary.none
  end

  def require_owner
    return if owner?

    redirect_to root_path, alert: "That part of the library is for the owner only."
  end

  # Owning the library in play, as opposed to the owner flag on
  # the account: a member who owns a different library manages
  # only their own. Managing a library (its books, its readers,
  # its requests and invites) requires owning THAT library, so
  # in someone else's library the same account is just a member
  # who can visit and request.
  def current_library_owner?
    current_user.present? && current_library.owner_id == current_user.id
  end

  def require_current_library_owner
    return if current_library_owner?

    redirect_to root_path, alert: "That part of the library is for its owner only."
  end

  def require_owner_of(library)
    return if current_user.present? && library&.owner_id == current_user.id

    redirect_to root_path, alert: "That part of the library is for its owner only."
  end

  # Mail must never break the request that triggered it: an SMTP
  # hiccup (or mail simply not being configured yet) shouldn't fail
  # a borrow request, so delivery errors are logged and swallowed.
  def deliver_safely(mail)
    mail.deliver_now
  rescue StandardError => e
    Rails.logger.error("Mail delivery failed: #{e.class}: #{e.message}")
  end
end
