class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :membership_requests, dependent: :destroy
  has_many :membership_invites, dependent: :destroy
  has_many :owner_invites, dependent: :destroy
  has_many :notifications, dependent: :destroy
  has_many :reading_statuses, dependent: :destroy
  has_one :owned_library, class_name: "BookLibrary", foreign_key: :owner_id, dependent: :nullify
  belongs_to :borrower, optional: true
  # Every member record this account holds, one per library it
  # belongs to. The borrower above is the primary (first) one;
  # membership itself is read through these records.
  has_many :borrowers, dependent: :nullify

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  # A floor under password length: has_secure_password checks
  # that a password is present but sets no minimum, so without
  # this a one-character password would pass.
  validates :password, length: { minimum: 8 }, allow_nil: true

  before_create :claim_borrower_record
  before_create :make_first_user_owner
  after_save :stamp_claimed_borrower

  # Grants this account membership of a library: links the member
  # record with this email in that library, creating it first if
  # none exists. Every door into membership (owner pre-adding a
  # record, an approved join request, an accepted invite, the
  # invite link) ends here. With no library named it means the
  # library of the account's primary member record, or the
  # default library: the behaviour every existing door was
  # written against while there was effectively one library.
  def activate_membership!(library: nil, notify_owner: false)
    library ||= borrower&.book_library || BookLibrary.default_library

    existing = borrower_for(library)
    return existing if existing

    record = Borrower.where(book_library: library).where("LOWER(email) = ?", email_address).first
    record ||= Borrower.new(name: name.presence || email_address.split("@").first,
                            email: email_address,
                            standing: 100,
                            book_library: library)
    record.user = self
    record.save!

    # The primary record stays the first one the account ever
    # held; joining another library adds a record without
    # moving it.
    update!(borrower: record) if borrower_id.blank?
    Notification.member_joined!(record) if notify_owner
    record
  end

  # This account's member record in one library, or nil. The
  # primary-record fallback keeps accounts working whose records
  # predate the per-library link (borrowers.user_id).
  def borrower_for(library)
    return nil if library.nil?

    borrowers.find_by(book_library_id: library.id) ||
      (borrower if borrower&.book_library_id == library.id)
  end

  # Every library this account can see: the one it owns, plus
  # every one it holds a member record in. Access is resolved
  # from ownership and membership, never just assumed from
  # there being one library in the world.
  def accessible_libraries
    ids = [ owned_library&.id, borrower&.book_library_id, *borrowers.map(&:book_library_id) ].compact.uniq
    BookLibrary.where(id: ids).where(suspended_at: nil)
  end

  # Ids of every member record this account holds, the primary
  # included. Request and loan lists span all of them.
  def member_record_ids
    (borrowers.ids + [ borrower_id ]).compact.uniq
  end

  # Ownership with no suspension check: whose library it is,
  # whether or not it is currently in play. Recording returns
  # keys off this, so books can come back during a suspension.
  def owns_library?(library)
    library.present? && owned_library&.id == library.id
  end

  # A suspended library is not owned in any way that counts:
  # its librarian can neither manage it nor act as its owner
  # until the app owner brings it back.
  def owns?(library)
    owns_library?(library) && !library.suspended?
  end

  def member_of?(library)
    library.present? && borrower_for(library).present?
  end

  private

  # If a borrower record already exists with this email address, link it
  # so the new account inherits that borrower's loans and reading lists.
  def claim_borrower_record
    self.borrower ||= Borrower.where("LOWER(email) = ?", email_address).first
  end

  # Keep the per-library link in step with the claim above: a
  # claimed record belongs to this account.
  def stamp_claimed_borrower
    borrower.update!(user_id: id) if borrower.present? && borrower.user_id.blank?
  end

  # The first account created owns the library.
  def make_first_user_owner
    self.owner = true if User.count.zero?
  end
end
