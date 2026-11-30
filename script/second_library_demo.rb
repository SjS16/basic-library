# A throwaway second library for trying the multi-library
# features locally: a second owner, "Maya", who is also a
# member of the main library, so her account can reach two
# libraries and the switcher appears. Dev database only.
# Run with: bin/rails runner script/second_library_demo.rb
raise "This demo script is for the development database only." unless Rails.env.development?

main = BookLibrary.default_library

maya = User.find_or_initialize_by(email_address: "maya@example.com")
if maya.new_record?
  maya.name = "Maya"
  maya.password = "password123"
  maya.save!
end

mayas = BookLibrary.find_or_create_by!(owner: maya) { |library| library.name = "Maya's Library" }

member = Borrower.find_or_initialize_by(email: "maya@example.com")
member.name = "Maya"
member.book_library = main
member.standing = 100
member.save!
maya.update!(borrower: member) unless maya.borrower_id == member.id

# A few books of Maya's own, so her catalogue looks different
# from the main library's when you switch between them.
[
  [ "The Left Hand of Darkness", "Ursula K. Le Guin" ],
  [ "Piranesi", "Susanna Clarke" ]
].each do |title, author|
  Book.find_or_create_by!(title: title, author: author, book_library: mayas) do |book|
    book.in_library = true
    book.available = true
  end
end

# A wish on Maya's list that the main library already owns, so
# her list shows the cross-library chip naming the main library.
real = main.books.in_library.order(:title).first
if real
  wish = Book.find_or_initialize_by(title: real.title, author: real.author, book_library: mayas)
  wish.in_library = false
  wish.available = false
  wish.isbn = real.isbn
  wish.save!
  ReadingStatus.find_or_create_by!(borrower: member, book: wish) { |status| status.status = :want_to_read }
  puts "Maya wishes for: #{real.title} (the main library has a copy)"
end

puts "Done. Sign in as maya@example.com / password123 and look for the library switcher in the nav."
puts "Maya owns #{mayas.name} and is a member of #{main.name}."
