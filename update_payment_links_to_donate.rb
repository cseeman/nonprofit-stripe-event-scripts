#!/usr/bin/env ruby
# frozen_string_literal: true

# Orchestra Omaha - One-off: Update existing Payment Links to "Donate" button
#
# Finds active Payment Links tagged with metadata.event = EVENT_KEY and
# updates their submit_type to "donate" so the checkout button reads
# "Donate" instead of the default "Pay" / "Buy".
#
# Existing URLs are preserved (no QR code regeneration needed).
#
# Usage
#   export STRIPE_API_KEY=sk_live_...   # or sk_test_ to verify first
#   ruby update_payment_links_to_donate.rb

require "stripe"

EVENT_KEY = "stage_and_screen_2026"
NEW_SUBMIT_TYPE = "donate"

Stripe.api_key = ENV.fetch("STRIPE_API_KEY") do
  abort "ERROR: STRIPE_API_KEY environment variable not set."
end

mode = Stripe.api_key.start_with?("sk_test_") ? "TEST" : "LIVE"
puts "Stripe mode:   #{mode}"
puts "Event:         #{EVENT_KEY}"
puts "Setting submit_type -> #{NEW_SUBMIT_TYPE}"
puts
print "Proceed in #{mode} mode? [y/N]: "
abort "Aborted." unless $stdin.gets.chomp.downcase == "y"

updated = 0
skipped = 0
failed = 0

Stripe::PaymentLink.list(limit: 100, active: true).auto_paging_each do |link|
  next unless link.metadata && link.metadata["event"] == EVENT_KEY

  label = "#{link.metadata["type"]}/#{link.metadata["tier"] || "default"}"

  if link.submit_type == NEW_SUBMIT_TYPE
    puts "Skip   #{link.id}  [#{label}]  (already #{NEW_SUBMIT_TYPE})"
    skipped += 1
    next
  end

  begin
    Stripe::PaymentLink.update(link.id, submit_type: NEW_SUBMIT_TYPE)
    puts "Update #{link.id}  [#{label}]  was: #{link.submit_type || "auto"}"
    updated += 1
  rescue Stripe::InvalidRequestError => e
    puts "FAIL   #{link.id}  [#{label}]  #{e.message}"
    failed += 1
  end
end

puts
puts "Done. Updated: #{updated}, Skipped: #{skipped}, Failed: #{failed}"

if failed.positive?
  puts
  puts "If submit_type cannot be updated on existing links in your Stripe"
  puts "account, the fallback is to deactivate the old links and re-run"
  puts "create_pops_event_in_stripe.rb to create new ones. That will"
  puts "produce NEW URLs, so you would need to regenerate QR codes and"
  puts "update anywhere the links are shared (homepage, social, posters)."
end
