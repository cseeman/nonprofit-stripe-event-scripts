#!/usr/bin/env ruby
# frozen_string_literal: true

# Orchestra Omaha - One-off: Add a "shout-out message" custom field to the
# existing Shout-Out Payment Link.
#
# Adds a required short-text custom field that buyers fill in at checkout
# with the message they want read from the stage. Existing URL is preserved.
#
# Usage
#   export STRIPE_API_KEY=sk_live_...   # or sk_test_ to verify first
#   ruby add_shoutout_message_field.rb

require "stripe"

EVENT_KEY = "stage_and_screen_2026"

SHOUTOUT_CUSTOM_FIELDS = [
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
]

Stripe.api_key = ENV.fetch("STRIPE_API_KEY") do
  abort "ERROR: STRIPE_API_KEY environment variable not set."
end

mode = Stripe.api_key.start_with?("sk_test_") ? "TEST" : "LIVE"
puts "Stripe mode: #{mode}"
puts "Adding shout-out message custom field for: #{EVENT_KEY}"
puts
print "Proceed in #{mode} mode? [y/N]: "
abort "Aborted." unless $stdin.gets.chomp.downcase == "y"

updated = 0
failed = 0

Stripe::PaymentLink.list(limit: 100, active: true).auto_paging_each do |link|
  next unless link.metadata && link.metadata["event"] == EVENT_KEY
  next unless link.metadata["type"] == "shout_out"

  begin
    Stripe::PaymentLink.update(link.id, custom_fields: SHOUTOUT_CUSTOM_FIELDS)
    puts "Updated #{link.id}"
    updated += 1
  rescue Stripe::InvalidRequestError => e
    puts "FAIL #{link.id}: #{e.message}"
    failed += 1
  end
end

puts
puts "Done. Updated: #{updated}, Failed: #{failed}"

if updated.positive?
  puts
  puts "Open the link in a browser to confirm the message field appears."
end
