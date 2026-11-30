# My Library

A personal library app for lending books to friends, live at
[library.stephcoffey.ca](https://library.stephcoffey.ca).

Everyone gets their own library. Members can browse each other's shelves,
request to borrow, keep a nightstand of what they are reading, want to read
and have read (with star ratings), and recommend books to fellow members of
the same library. Owners manage their readers, lending and requests, and a
member's standing score keeps borrowing honest: late returns cost points,
and borrowing pauses below 50.

## Stack

- Ruby on Rails 8.1 with a React front end (jsbundling + esbuild, Tailwind)
- SQLite for development and test, PostgreSQL (Neon) in production
- Hosted on Render; transactional email via Resend

## Running it locally

```
bundle install
yarn install
bin/rails db:prepare
bin/dev
```

To play with a ready-made world of three libraries and seven people
(sign-in details are printed at the end):

```
bin/rails runner script/playground_seed.rb
```

## Tests

```
bin/rails test
bin/rails test:system
bin/rubocop
bin/brakeman --no-pager
bin/bundler-audit check
```

## Deployment

Pushing to `main` deploys to Render automatically, including migrations.
Production needs `DATABASE_URL` (Neon), `MAIL_FROM` and `APP_HOST` set in
the Render dashboard.

## Notes

- This repo is public. Fixtures and the playground seed use invented people
  only; never commit real member names or email addresses.
- Invite links are per library: the link on a library's My Readers page
  joins new members to that library only.
