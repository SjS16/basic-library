# Adds a handful of distinctive books to Maya's library so the
# multi-library views have something obvious to show. Development
# database only; safe to run more than once.
unless Rails.env.development?
  abort "Development only: run with bin/rails runner in development."
end

maya = User.find_by(email_address: "maya@example.com")
abort "No Maya account: run script/second_library_demo.rb first." unless maya&.owned_library

library = maya.owned_library

books = [
  { title: "The Midnight Library", author: "Matt Haig", available: true },
  { title: "Klara and the Sun", author: "Kazuo Ishiguro", available: true },
  { title: "Project Hail Mary", author: "Andy Weir", available: false },
  { title: "The Song of Achilles", author: "Madeline Miller", available: true },
  { title: "Braiding Sweetgrass", author: "Robin Wall Kimmerer", available: true }
]

books.each do |attrs|
  book = library.books.find_or_initialize_by(title: attrs[:title])
  book.assign_attributes(author: attrs[:author], in_library: true, available: attrs[:available])
  book.save!
  puts "#{book.title} (#{book.available? ? 'available' : 'checked out'})"
end

puts "Maya's Library now holds #{library.books.in_library.count} books."
