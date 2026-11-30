# Read-only inspection: every library's member records,
# with the details that tell duplicates apart. Changes
# nothing. Run against production the same way as the
# backfill:
#
#   DATABASE_URL='...' bin/rails runner script/inspect_library_members.rb
#
BookLibrary.find_each do |library|
  puts "== #{library.name} (owner: #{library.owner&.name || library.owner&.email_address || 'none'}) — #{library.borrowers.count} members"
  library.borrowers.order(:id).each do |record|
    linked = record.user ? "account #{record.user.email_address}" : "unclaimed"
    puts "  ##{record.id} #{record.name.inspect} email=#{record.email.inspect} #{linked} created=#{record.created_at.to_date} loans=#{record.loans.count} statuses=#{record.reading_statuses.count} requests=#{record.borrow_requests.count}"
  end
end
