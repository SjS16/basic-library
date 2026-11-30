# One-time backfill: libraries created before founding
# members existed (Nov 30, 2026) were born empty, with no
# record for their librarian and none for the app owner.
# Seeding is idempotent (existing records are skipped), so
# this is safe to run more than once, in any environment.
#
#   bin/rails runner script/backfill_founding_members.rb
#
# In production, run it from the Render shell after the
# deploy that carries seed_founding_members has landed.
BookLibrary.find_each do |library|
  before = library.borrowers.count
  library.seed_founding_members
  added = library.borrowers.count - before
  puts "#{library.name}: #{added} founding member(s) added (#{library.borrowers.count} total)"
end
