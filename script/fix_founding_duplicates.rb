# One-time cleanup for the first founding-members backfill
# (Nov 30, 2026). That seeding only checked for a member
# record already linked to the person's account, so in a
# library where the librarian had already added someone as
# an unclaimed record (by name, or by an email that does
# not match the account's), it created a second, linked
# record for the same person.
#
# For every such pair, the ORIGINAL record is the one that
# carries any history, so it gets claimed (linked to the
# account) and the backfill's record is removed, but only
# when that newer record is provably empty. Anything
# ambiguous is skipped and reported, never merged blind.
#
#   DATABASE_URL='...' bin/rails runner script/fix_founding_duplicates.rb
#
# Safe to re-run: once a pair is merged, it no longer
# matches the pattern.

def history_of(record)
  {
    loans: record.loans.count,
    borrow_requests: record.borrow_requests.count,
    reading_statuses: record.reading_statuses.count,
    recommendations_sent: record.recommendations_sent.count,
    recommendations_received: record.recommendations_received.count
  }
end

BookLibrary.find_each do |library|
  library.borrowers.where.not(user_id: nil).find_each do |record|
    candidates = library.borrowers.where(user_id: nil).select do |other|
      same_email = record.email.present? && other.email.present? &&
                   other.email.downcase == record.email.downcase
      same_name = other.name.to_s.strip.downcase == record.name.to_s.strip.downcase
      same_email || same_name
    end

    next if candidates.empty?

    if candidates.size > 1
      puts "#{library.name}: SKIPPED #{record.name} — #{candidates.size} possible originals; merge by hand"
      next
    end

    original = candidates.first
    history = history_of(record)
    if history.values.all?(&:zero?)
      original.update!(user_id: record.user_id)
      record.destroy!
      puts "#{library.name}: claimed the original record for #{original.name} and removed the empty duplicate"
    else
      puts "#{library.name}: SKIPPED #{record.name} — the newer record has history #{history.inspect}; merge by hand"
    end
  end
end
puts "Done."
