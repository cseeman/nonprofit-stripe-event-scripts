#!/usr/bin/env ruby
# frozen_string_literal: true

# Orchestra Omaha - Stripe Pops Concert Setup
#
# One-time setup script that creates Stripe Products, Prices, and Payment Links
# for an Orchestra Omaha pops concert (raffle tickets + shout-outs).
#
# Usage
#   1. Install the stripe gem:
#        gem install stripe
#
#   2. Set your Stripe API key (TEST first, then re-run with LIVE):
#        export STRIPE_API_KEY=sk_test_...    # test mode
#        export STRIPE_API_KEY=sk_live_...    # live mode
#
#      Tip: store keys in 1Password / a .env file. Never commit them.
#
#   3. Review/edit the CONFIG section below to match this year's prices.
#
#   4. Run:
#        ruby create_pops_event_in_stripe.rb
#
# What it creates
#   - 1 Product: "<EVENT_NAME> - Raffle Ticket"
#       with one Price per bundle, and one Payment Link per bundle
#   - 1 Product: "<EVENT_NAME> - Shout-Out"
#       with one Price and one Payment Link (adjustable quantity)
#
# Generate QR codes from the Stripe dashboard for each Payment Link URL
# the script prints out at the end.

require "stripe"

# ============================================================
# CONFIG  -  Edit these for each event
# ============================================================

EVENT_NAME = "Stage & Screen 2026"
EVENT_KEY = "stage_and_screen_2026" # used in metadata, no spaces
EVENT_DATE = "2026-05-17"

# Raffle bundle pricing. Add or remove rows as needed. Amounts in cents.
RAFFLE_BUNDLES = [
  {name: "1 Raffle Ticket", amount_cents: 6_00, tier: "single"},
  {name: "5 Raffle Tickets", amount_cents: 25_00, tier: "bundle_5"},
  {name: "Arm Pull", amount_cents: 55_00, tier: "arm_pull"}
].freeze

# Shout-out single price (buyers can adjust quantity at checkout).
SHOUT_OUT = {name: "Shout-Out", amount_cents: 10_00}.freeze

THANK_YOU_MESSAGE = "Thank you for supporting Orchestra Omaha's #{EVENT_NAME} concert!"

# ============================================================

Stripe.api_key = ENV.fetch("STRIPE_API_KEY") do
  abort "ERROR: STRIPE_API_KEY environment variable not set."
end

mode = Stripe.api_key.start_with?("sk_test_") ? "TEST" : "LIVE"
puts "Stripe mode: #{mode}"
puts "Event:       #{EVENT_NAME}"
puts
print "Proceed in #{mode} mode? [y/N]: "
abort "Aborted." unless $stdin.gets.chomp.downcase == "y"

event_metadata = {
  event: EVENT_KEY,
  event_date: EVENT_DATE
}

def dollars(cents)
  format("$%.2f", cents / 100.0)
end

# ------------------------------------------------------------
# Raffle Ticket: product + bundle prices + payment links
# ------------------------------------------------------------

puts "\n== Creating Raffle Ticket product =="

raffle_product = Stripe::Product.create(
  name: "Orchestra Omaha's #{EVENT_NAME} - Raffle Ticket",
  description: "Pre-concert raffle ticket for Orchestra Omaha's #{EVENT_NAME} pops concert. Drawing held during the concert.",
  statement_descriptor: "OOMAHA RAFFLE",
  metadata: event_metadata.merge(type: "raffle_ticket")
)
puts "  Product: #{raffle_product.id}"

raffle_results = RAFFLE_BUNDLES.map do |bundle|
  price = Stripe::Price.create(
    product: raffle_product.id,
    unit_amount: bundle[:amount_cents],
    currency: "usd",
    nickname: bundle[:name],
    metadata: event_metadata.merge(type: "raffle_ticket", tier: bundle[:tier])
  )

  link = Stripe::PaymentLink.create(
    line_items: [{price: price.id, quantity: 1}],
    submit_type: "donate",
    metadata: event_metadata.merge(type: "raffle_ticket", tier: bundle[:tier]),
    after_completion: {
      type: "hosted_confirmation",
      hosted_confirmation: {custom_message: THANK_YOU_MESSAGE}
    }
  )

  puts "  Price [#{bundle[:tier]}]: #{price.id}  (#{dollars(bundle[:amount_cents])})"
  puts "  Link  [#{bundle[:tier]}]: #{link.url}"

  {tier: bundle[:tier], name: bundle[:name], price_id: price.id, link_url: link.url}
end

# ------------------------------------------------------------
# Shout-Out: product + price + payment link
# ------------------------------------------------------------

puts "\n== Creating Shout-Out product =="

shoutout_product = Stripe::Product.create(
  name: "Orchestra Omaha's #{EVENT_NAME} - Shout-Out",
  description: "Personal shout-out announced from the stage during Orchestra Omaha's #{EVENT_NAME} pops concert.",
  statement_descriptor: "OOMAHA SHOUTOUT",
  metadata: event_metadata.merge(type: "shout_out")
)
puts "  Product: #{shoutout_product.id}"

shoutout_price = Stripe::Price.create(
  product: shoutout_product.id,
  unit_amount: SHOUT_OUT[:amount_cents],
  currency: "usd",
  nickname: SHOUT_OUT[:name],
  metadata: event_metadata.merge(type: "shout_out")
)
puts "  Price: #{shoutout_price.id}  (#{dollars(SHOUT_OUT[:amount_cents])})"

shoutout_link = Stripe::PaymentLink.create(
  line_items: [{
    price: shoutout_price.id,
    quantity: 1,
    adjustable_quantity: {enabled: true, minimum: 1, maximum: 10}
  }],
  submit_type: "donate",
  custom_fields: [
    {
      key: "shoutout_message",
      label: {type: "custom", custom: "Your shout-out (we will read this from the stage)"},
      type: "text",
      text: {minimum_length: 1, maximum_length: 200}
    },
    {
      key: "shoutout_from",
      label: {type: "custom", custom: "From (leave blank if anonymous)"},
      type: "text",
      text: {maximum_length: 100},
      optional: true
    }
  ],
  metadata: event_metadata.merge(type: "shout_out"),
  after_completion: {
    type: "hosted_confirmation",
    hosted_confirmation: {custom_message: THANK_YOU_MESSAGE}
  }
)
puts "  Link:  #{shoutout_link.url}"

# ------------------------------------------------------------
# Summary
# ------------------------------------------------------------

puts "\n#{"=" * 60}"
puts "SUMMARY  -  #{EVENT_NAME}  (#{mode} mode)"
puts "=" * 60

puts "\nRaffle Ticket Product: #{raffle_product.id}"
raffle_results.each do |r|
  puts "  #{r[:name].ljust(20)} #{r[:link_url]}"
end

puts "\nShout-Out Product: #{shoutout_product.id}"
puts "  #{"Shout-Out".ljust(20)} #{shoutout_link.url}"

puts "\nNext steps:"
puts "  1. Open each Payment Link in the Stripe Dashboard"
puts "  2. Click \"QR code\" to download the QR image for printed signage"
puts "  3. Run this script with sk_live_... once you have verified test mode"
puts "  4. Save the live URLs into a treasurer doc / event run sheet"
puts
puts "Done."
