# A whole little world for playing with the multi-library app
# locally: three libraries, owners who belong to each other's
# libraries, members in one or two libraries, books out,
# overdue, wished for and requested, and queues with something
# in them. Development database only, and safe to re-run:
# everything is found or created, never duplicated.
#
# Run with: bin/rails runner script/playground_seed.rb
# Every account's password is password123.
raise "This seed is for the development database only." unless Rails.env.development?

PASSWORD = "password123"

def demo_user(name, email)
  user = User.find_or_initialize_by(email_address: email)
  if user.new_record?
    user.name = name
    user.password = PASSWORD
    user.save!
  end
  user
end

def demo_book(library, title, author, isbn: nil, genre: nil)
  Book.find_or_create_by!(title: title, book_library: library) do |book|
    book.author = author
    book.isbn = isbn
    book.genre = genre
    book.in_library = true
    book.available = true
  end
end

def demo_wish(library, title, author, isbn: nil)
  wish = Book.find_or_initialize_by(title: title, author: author, book_library: library)
  wish.isbn = isbn
  wish.in_library = false
  wish.available = false
  wish.save!
  wish
end

def demo_loan(borrower, book, checked_out:, due:)
  return if book.current_loan

  Loan.create!(borrower: borrower, book: book, checked_out_at: checked_out, due_date: due)
end

# --- People and libraries -----------------------------------

steph = demo_user("Steph", "steph@example.com")
steph.update!(owner: true) unless steph.owner? # the app owner, so Librarians opens
stephs = steph.owned_library || BookLibrary.create!(name: "Steph's Library", owner: steph)

maya = demo_user("Maya", "maya@example.com")
mayas = maya.owned_library || BookLibrary.create!(name: "Maya's Library", owner: maya)

jules = demo_user("Jules", "jules@example.com")
jules_library = jules.owned_library || BookLibrary.create!(name: "Jules's Library", owner: jules)

sam = demo_user("Sam", "sam@example.com")
priya = demo_user("Priya", "priya@example.com")
hopeful = demo_user("Hopeful", "hopeful@example.com")

# Memberships. The first library an account joins stays its
# primary; later joins add records without moving it.
steph.activate_membership!(library: stephs)
steph.activate_membership!(library: mayas)
steph.activate_membership!(library: jules_library)
maya.activate_membership!(library: stephs)
jules.activate_membership!(library: mayas)
sam.activate_membership!(library: stephs)
sam.activate_membership!(library: mayas)
priya.activate_membership!(library: stephs)

# A name-only reader in Steph's library: no account, added by
# the owner the way the quick-add does it.
tom = Borrower.find_or_create_by!(name: "Tom Reader", book_library: stephs) { |b| b.standing = 100 }

steph_in_stephs = steph.borrower_for(stephs)
steph_in_mayas = steph.borrower_for(mayas)
maya_in_stephs = maya.borrower_for(stephs)
sam_in_stephs = sam.borrower_for(stephs)
sam_in_mayas = sam.borrower_for(mayas)
priya_in_stephs = priya.borrower_for(stephs)

# --- Books ----------------------------------------------------

midnight_stephs = demo_book(stephs, "The Midnight Library", "Matt Haig", isbn: "9780525559474", genre: "Fiction")
braiding = demo_book(stephs, "Braiding Sweetgrass", "Robin Wall Kimmerer", genre: "Nature")
achilles = demo_book(stephs, "The Song of Achilles", "Madeline Miller", genre: "Fiction")
klara = demo_book(stephs, "Klara and the Sun", "Kazuo Ishiguro", genre: "Science Fiction")
piranesi_stephs = demo_book(stephs, "Piranesi", "Susanna Clarke", genre: "Fantasy")

midnight_mayas = demo_book(mayas, "The Midnight Library", "Matt Haig", isbn: "9780525559474", genre: "Fiction")
left_hand = demo_book(mayas, "The Left Hand of Darkness", "Ursula K. Le Guin", genre: "Science Fiction")
hail_mary = demo_book(mayas, "Project Hail Mary", "Andy Weir", genre: "Science Fiction")
gentleman = demo_book(mayas, "A Gentleman in Moscow", "Amor Towles", genre: "Fiction")
dune_mayas = demo_book(mayas, "Dune", "Frank Herbert", isbn: "9780441172719", genre: "Science Fiction")

demo_book(jules_library, "The Name of the Wind", "Patrick Rothfuss", genre: "Fantasy")
demo_book(jules_library, "Circe", "Madeline Miller", genre: "Fiction")

# --- Loans -----------------------------------------------------

demo_loan(tom, braiding, checked_out: 5.days.ago, due: 9.days.from_now)
demo_loan(priya_in_stephs, achilles, checked_out: 19.days.ago, due: 5.days.ago) # overdue
demo_loan(sam_in_mayas, hail_mary, checked_out: 10.days.ago, due: 4.days.from_now)

# One returned loan, a day late, for history.
if klara.loans.where(borrower: maya_in_stephs).empty?
  Loan.create!(borrower: maya_in_stephs, book: klara, checked_out_at: 30.days.ago, due_date: 16.days.ago, returned_at: 15.days.ago)
  klara.update!(available: true) # the return callback already ran; keep re-runs honest
end

# --- Reading lists ----------------------------------------------

# Sam wishes for Dune from his home library; Maya's owns a
# copy, so his Nightstand chip names her library.
dune_wish = demo_wish(stephs, "Dune", "Frank Herbert", isbn: "9780441172719")
ReadingStatus.find_or_create_by!(borrower: sam_in_stephs, book: dune_wish) { |s| s.status = :want_to_read }

# Steph wishes for Project Hail Mary; Maya's copy is out, so
# her chip says checked out.
hail_mary_wish = demo_wish(stephs, "Project Hail Mary", "Andy Weir")
ReadingStatus.find_or_create_by!(borrower: steph_in_stephs, book: hail_mary_wish) { |s| s.status = :want_to_read }

ReadingStatus.find_or_create_by!(borrower: priya_in_stephs, book: klara) { |s| s.status = :currently_reading }
ReadingStatus.find_or_create_by!(borrower: priya_in_stephs, book: midnight_stephs) { |s| s.status = :read; s.rating = 5 }
ReadingStatus.find_or_create_by!(borrower: maya_in_stephs, book: braiding) { |s| s.status = :read; s.rating = 4 }
ReadingStatus.find_or_create_by!(borrower: sam_in_mayas, book: left_hand) { |s| s.status = :want_to_read }

# --- Requests, invites, recommendations --------------------------

BorrowRequest.find_or_create_by!(borrower: priya_in_stephs, book: piranesi_stephs) { |r| r.status = :pending }
BorrowRequest.find_or_create_by!(borrower: sam_in_mayas, book: left_hand) { |r| r.status = :pending }
BorrowRequest.find_or_create_by!(borrower: steph_in_mayas, book: gentleman) { |r| r.status = :pending }

MembershipRequest.find_or_create_by!(user: hopeful, book_library: mayas) { |r| r.status = :pending }
MembershipRequest.find_or_create_by!(user: hopeful, book_library: stephs) { |r| r.status = :pending }
MembershipInvite.find_or_create_by!(user: jules, book_library: stephs) { |i| i.status = :pending }

Recommendation.find_or_create_by!(recommender: priya_in_stephs, recipient: steph_in_stephs, book: midnight_stephs) do |rec|
  rec.note = "You would love the premise."
  rec.status = :pending
end

puts "Playground ready. All passwords are #{PASSWORD}."
puts "  steph@example.com    app owner; owns #{stephs.name}; member of all three libraries"
puts "  maya@example.com     owns #{mayas.name}; member of #{stephs.name}"
puts "  jules@example.com    owns #{jules_library.name}; member of #{mayas.name}; invited to #{stephs.name}"
puts "  sam@example.com      member of #{stephs.name} and #{mayas.name}; has Project Hail Mary out"
puts "  priya@example.com    member of #{stephs.name}; an overdue book and a pending request"
puts "  hopeful@example.com  join requests pending at #{stephs.name} and #{mayas.name}"
puts "Libraries: #{BookLibrary.count} · Books: #{Book.in_library.count} · Members: #{Borrower.count} · Open loans: #{Loan.active.count} (#{Loan.overdue.count} overdue)"
