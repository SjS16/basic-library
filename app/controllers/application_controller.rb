class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :current_user, :owner?, :current_library, :accessible_libraries, :current_library_owner?

  # A record that fails validation inside a bang save (a
  # library cap reached during a join approval, say) answers
  # with the record's own messages instead of an error page.
  rescue_from ActiveRecord::RecordInvalid, with: :render_record_invalid

  private

  def render_record_invalid(exception)
    message = exception.record.errors.full_messages.to_sentence
    respond_to do |format|
      format.html { redirect_back fallback_location: root_path, alert: message }
      format.json { render json: { error: message }, status: :unprocessable_entity }
    end
  end

  def current_user
    Current.session&.user
  end

  def owner?
    current_user&.owner? || false
  end

  # The account's home library: the one it owns, else the one
  # its primary member record belongs to, else the default
  # library (the fallback for signed-out pages and brand-new
  # installs). Phase 3 retired the library switcher: pages that
  # manage a library anchor here, and browsing spans every
  # accessible library instead of the one in play.
  def current_library
    @current_library ||=
      usable_library(current_user&.owned_library) ||
      usable_library(current_user&.borrower&.book_library) ||
      BookLibrary.default_library
  end

  # A suspended library anchors nothing until the app owner
  # brings it back.
  def usable_library(library)
    library unless library&.suspended?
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
    return if current_user.present? && library&.owner_id == current_user.id && !library.suspended?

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
