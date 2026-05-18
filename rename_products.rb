#!/usr/bin/env ruby
# frozen_string_literal: true

# Orchestra Omaha - One-off: Rename Stripe Products
#
# Updates the product NAME and DESCRIPTION to use the longer form
# "Orchestra Omaha's Stage & Screen ..." while leaving the
# statement_descriptor (the short credit-card statement label) untouched.
#
# Statement descriptors are limited to 22 chars and show on donor's
# credit card statements, so they stay short ("OOMAHA RAFFLE" /
# "OOMAHA SHOUTOUT").
#
# Usage
#   export STRIPE_API_KEY=sk_live_...   # or sk_test_ first
#   ruby rename_products.rb

require "stripe"

EVENT_KEY = "stage_and_screen_2026"

PRODUCT_UPDATES = {
  "raffle_ticket" => {
    name: "Orchestra Omaha's Stage & Screen - Raffle Ticket",
    description: "Pre-concert raffle ticket for Orchestra Omaha's Stage & Screen pops concert. Drawing held during the concert."
  },
  "shout_out" => {
    name: "Orchestra Omaha's Stage & Screen - Shout-Out",
    description: "Personal shout-out announced from the stage during Orchestra Omaha's Stage & Screen pops concert."
  }
}

Stripe.api_key = ENV.fetch("STRIPE_API_KEY") do
  abort "ERROR: STRIPE_API_KEY environment variable not set."
end

mode = Stripe.api_key.start_with?("sk_test_") ? "TEST" : "LIVE"
puts "Stripe mode: #{mode}"
puts "Event:       #{EVENT_KEY}"
puts
print "Proceed in #{mode} mode? [y/N]: "
abort "Aborted." unless $stdin.gets.chomp.downcase == "y"

updated = 0
skipped = 0
failed = 0

Stripe::Product.list(limit: 100, active: true).auto_paging_each do |product|
  next unless product.metadata && product.metadata["event"] == EVENT_KEY
  type = product.metadata["type"]
  changes = PRODUCT_UPDATES[type]
  next unless changes

  if product.name == changes[:name] && product.description == changes[:description]
    puts "Skip   #{product.id}  [#{type}]  (already updated)"
    skipped += 1
    next
  end

  begin
    Stripe::Product.update(product.id, name: changes[:name], description: changes[:description])
    puts "Update #{product.id}  [#{type}]"
    puts "         name: #{changes[:name]}"
    updated += 1
  rescue Stripe::InvalidRequestError => e
    puts "FAIL   #{product.id}  [#{type}]  #{e.message}"
    failed += 1
  end
end

puts
puts "Done. Updated: #{updated}, Skipped: #{skipped}, Failed: #{failed}"
puts
puts "Note: statement_descriptor (credit card statement label) is NOT changed."
puts "      It remains 'OOMAHA RAFFLE' / 'OOMAHA SHOUTOUT' (22-char limit)."
