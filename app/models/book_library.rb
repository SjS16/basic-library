class BookLibrary < ApplicationRecord
  # Named BookLibrary because the app itself is the Library module
  # (config/application.rb): a top-level Library model could never
  # load alongside it.
  belongs_to :owner, class_name: "User", optional: true
  has_many :books, dependent: :destroy
  has_many :borrowers, dependent: :destroy

  validates :name, presence: true
  # Caps the app owner may set per library; nil means no
  # limit. Enforced where books and member records are made.
  validates :max_books, :max_members, numericality: { only_integer: true, greater_than_or_equal_to: 1, allow_nil: true }

  # A suspended library is out of play: invisible to its
  # members, unmanageable by its librarian, deleted never.
  def suspended?
    suspended_at.present?
  end

  # A library is born with two members: its own librarian,
  # so they can keep lists and ratings on their own shelves,
  # and the app owner, so the new library joins the network
  # from day one instead of sitting dark until its owner
  # thinks to invite her. Both are ordinary member records:
  # they appear in the Members list, and the librarian can
  # remove either like anyone else's. Called explicitly by
  # the two places a library is created for someone (the
  # promote action and owner-invite acceptance), never as a
  # callback, so libraries built in tests or seeds stay as
  # empty as they were made.
  def seed_founding_members
    add_member_record_for(owner)
    app_owner = User.where(owner: true).where.not(id: owner_id).first
    add_member_record_for(app_owner) if app_owner
    self
  end

  private

  def add_member_record_for(account)
    return if account.nil?
    return if borrowers.exists?(user_id: account.id)

    # The library may already hold a record for this person
    # that no account has claimed yet (the librarian added
    # them by email before they signed up, say). Claim that
    # record instead of starting a second one: it carries
    # whatever history they have here. This is the same
    # email matching membership claiming uses elsewhere.
    claimable = borrowers.where(user_id: nil)
                         .where("LOWER(email) = ?", account.email_address.downcase)
                         .first
    if claimable
      claimable.update!(user: account)
      return
    end

    borrowers.create!(
      name: account.name.presence || account.email_address.split("@").first,
      email: account.email_address,
      standing: 100,
      user: account
    )
  end

  # Phase 1 of the multi-library design (see the design note):
  # exactly one library exists, and this is how the app finds it.
  # Later phases choose the library from the signed-in user's
  # ownerships and memberships instead of defaulting to the one.
  def self.default_library
    first || create!(name: "My Library", owner: User.where(owner: true).first || User.first)
  end
end
