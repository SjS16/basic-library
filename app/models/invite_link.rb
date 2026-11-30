class InviteLink < ApplicationRecord
  belongs_to :book_library

  validates :token, presence: true, uniqueness: true

  # One shareable signup link per library. Anyone who signs
  # up through a library's link becomes a member of THAT
  # library automatically. The library's owner can regenerate
  # the link, which invalidates the old one everywhere it
  # was shared.
  def self.for_library(library)
    find_or_create_by!(book_library: library) do |link|
      link.token = SecureRandom.urlsafe_base64(18)
    end
  end

  # The library a shared token belongs to, or nil when the
  # token is stale or made up.
  def self.library_for_token(token)
    return nil if token.blank?

    find_by(token: token)&.book_library
  end

  # The original app-wide link, kept for older callers: it
  # is simply the default library's link now.
  def self.current
    for_library(BookLibrary.default_library)
  end

  def self.valid_token?(token)
    library_for_token(token).present?
  end

  def regenerate!
    update!(token: SecureRandom.urlsafe_base64(18))
  end
end
