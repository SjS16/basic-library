class OwnerInvite < ApplicationRecord
  belongs_to :user

  # The app owner invites an existing account to become a
  # librarian: to own a library of its own. Only the app owner
  # sends these. Nothing happens until the invitee accepts,
  # which creates their library; becoming a librarian is by
  # invitation only, with no self-serve door.
  enum :status, { pending: 0, accepted: 1, declined: 2, revoked: 3 }

  scope :recent_first, -> { order(created_at: :desc) }

  validate :no_duplicate_pending_invite, on: :create
  validate :user_does_not_already_own_a_library, on: :create

  private

  def no_duplicate_pending_invite
    return unless user

    if OwnerInvite.where(user: user, status: :pending).exists?
      errors.add(:base, "That account already has a librarian invite waiting")
    end
  end

  def user_does_not_already_own_a_library
    return unless user

    if user.owned_library.present?
      errors.add(:base, "That account already runs a library")
    end
  end
end
