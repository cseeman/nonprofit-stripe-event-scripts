# Nonprofit Stripe Event Scripts

A small set of Ruby scripts a volunteer-run nonprofit (Orchestra Omaha) uses
to run a fundraising concert through Stripe: raffle ticket Payment Links,
on-stage shout-out purchases, and a post-event treasurer report.

If you run events for a small nonprofit and you've outgrown a spreadsheet but
don't want a full ticketing platform, this is a working example of what
"just Stripe + a few scripts" can look like.

## What's in here

| Script | What it does |
|---|---|
| `create_pops_event_in_stripe.rb` | One-time setup. Creates Products, Prices, and Payment Links for the event (raffle ticket bundles + shout-out). Prints the URLs so you can generate QR codes. |
| `add_shoutout_message_field.rb` | One-off. Adds the "shout-out message" custom field to an existing shout-out Payment Link (so we don't have to recreate it and lose the URL/QR). |
| `update_payment_links_to_donate.rb` | One-off. Changes the checkout button from "Pay" to "Donate" on existing event Payment Links. |
| `rename_products.rb` | One-off. Updates the display name/description on existing event Products without touching the credit-card statement descriptor. |
| `print_shoutouts.rb` | Day-of helper. Pulls completed shout-out purchases from Stripe and prints them in a format suitable for reading on stage. Supports `--watch`, `--totals`, and `--print` (page breaks). |
| `post_event_report.rb` | After the event. Totals raffle and shout-out sales, estimates Stripe fees, and writes an optional per-line-item CSV for the treasurer. |

Plus two operational docs:

- `day-of-playbook.md` - the full Saturday-night / Sunday-morning / on-site / post-event checklist
- `ipad-quick-reference.md` - a one-page volunteer cheat-sheet for the raffle table iPad

## How it works (the design in one paragraph)

Each event has an `EVENT_KEY` (e.g. `stage_and_screen_2026`). Every Product,
Price, Payment Link, and Checkout Session created for the event gets a
`metadata.event = EVENT_KEY` tag and a `metadata.type` of `raffle_ticket` or
`shout_out`. That single tag is how the reporting and print scripts find the
right transactions in Stripe without any local database. To run a new event
each year, copy the setup script, change `EVENT_KEY` and prices, and re-run.

## Setup

You need Ruby (3.0+) and the `stripe` gem.

```bash
bundle install   # or: gem install stripe
```

Get a Stripe API key from your account. **Use a test key first** to verify the
flow before pointing scripts at live mode.

```bash
export STRIPE_API_KEY=sk_test_...   # test mode
# ...
export STRIPE_API_KEY=sk_live_...   # only after you've verified in test
```

Every script prints the mode (TEST vs LIVE) and asks for confirmation before
making changes.

## Typical run

```bash
# 1. Stand up the event (test mode first, then live)
ruby create_pops_event_in_stripe.rb

# 2. Generate QR codes from the dashboard for each Payment Link URL
#    that the script printed. Print them for the raffle table.

# 3. Day of: check sales / shout-outs as they come in
ruby print_shoutouts.rb --totals
ruby print_shoutouts.rb --watch
ruby print_shoutouts.rb --print > shoutouts.txt

# 4. After the event: treasurer report
ruby post_event_report.rb
ruby post_event_report.rb --csv final-report.csv
```

## Security notes

- API keys are read from `STRIPE_API_KEY` and never committed. The repo's
  `.gitignore` excludes `.env` files and any generated CSVs/TXTs.
- Run test-mode first. The setup script creates real Stripe objects; in test
  mode they're harmless but in live mode you'll have real Products and live
  Payment Links to clean up if something is wrong.
- Restrict the live API key's scope if you can: this app only needs
  Products, Prices, Payment Links, and Checkout Sessions (read + write).
- Stripe receipts double as donor receipts. For gifts of $250 or more, US
  donors need a formal acknowledgment letter from the 501(c)(3) for tax
  purposes; the receipt alone is not sufficient.

## Adapting for your own event

1. Fork or copy this repo.
2. Edit the `CONFIG` block at the top of `create_pops_event_in_stripe.rb`
   (event name, key, date, raffle bundle prices, shout-out price).
3. Decide what kinds of items you want to sell. The two patterns here are:
   - **Fixed-quantity bundles** (raffle: 1 ticket, 5 tickets, arm pull) -
     one Price + one Payment Link per bundle.
   - **Adjustable-quantity with a custom field** (shout-out: $10 each, donor
     can buy multiple, donor types their message) - one Price + one Payment
     Link with `adjustable_quantity` and `custom_fields`.
4. Run in test mode, walk through checkout yourself, then re-run in live
   mode.
5. Edit the docs (`day-of-playbook.md`, `ipad-quick-reference.md`) for your
   venue, volunteer roles, and contact info.

## License

MIT. See [LICENSE](LICENSE).
