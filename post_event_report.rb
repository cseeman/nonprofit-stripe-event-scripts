#!/usr/bin/env ruby
# frozen_string_literal: true

# Orchestra Omaha - Stripe Pops Concert Post-Event Report
#
# Pulls totals for raffle tickets and shout-outs from Stripe and prints
# a treasurer-friendly summary. Optionally writes a CSV alongside.
#
# Usage
#   1. Make sure the stripe gem is installed:
#        gem install stripe
#
#   2. Set your Stripe API key (must match the mode you sold in):
#        export STRIPE_API_KEY=sk_live_...    # for real sales
#        export STRIPE_API_KEY=sk_test_...    # to test the script
#
#   3. Edit the CONFIG section so EVENT_KEY matches the metadata used in
#      create_pops_event_in_stripe.rb, and adjust the date window.
#
#   4. Run:
#        ruby post_event_report.rb
#        ruby post_event_report.rb --csv report.csv
#
# What it does
#   - Lists all completed Checkout Sessions in the date window
#   - Filters to sessions whose metadata.event matches EVENT_KEY
#   - Groups line items by product name + price nickname
#   - Prints item counts, gross revenue, estimated Stripe fees, and net
#   - Optionally writes a CSV with one row per line item

require "stripe"
require "csv"
require "date"
require "optparse"

# ============================================================
# CONFIG  -  Edit these for each event
# ============================================================

EVENT_KEY = "stage_and_screen_2026" # must match metadata.event from setup script
START_DATE = Date.parse("2026-04-15") # earliest sale to include
END_DATE = Date.parse("2026-05-31") # latest sale to include (inclusive)

# Stripe standard pricing for card-present + online charges (verify in your
# account; nonprofits sometimes get reduced rates).
STRIPE_PERCENT_FEE = 0.029
STRIPE_FIXED_FEE_CENTS = 30

# ============================================================

options = {csv_path: nil}
OptionParser.new do |opts|
  opts.banner = "Usage: ruby post_event_report.rb [--csv <path>]"
  opts.on("--csv PATH", "Write a per-line-item CSV to PATH") { |p| options[:csv_path] = p }
end.parse!

Stripe.api_key = ENV.fetch("STRIPE_API_KEY") do
  abort "ERROR: STRIPE_API_KEY environment variable not set."
end

mode = Stripe.api_key.start_with?("sk_test_") ? "TEST" : "LIVE"

puts "Stripe mode:    #{mode}"
puts "Event key:      #{EVENT_KEY}"
puts "Date window:    #{START_DATE} to #{END_DATE} (inclusive)"
puts

def dollars(cents)
  format("$%.2f", cents / 100.0)
end

# ------------------------------------------------------------
# Pull completed Checkout Sessions in the date window
# ------------------------------------------------------------

window_start = START_DATE.to_time.to_i
window_end = (END_DATE + 1).to_time.to_i - 1 # include all of END_DATE

sessions = []
Stripe::Checkout::Session.list(
  expand: ["data.line_items"],
  status: "complete",
  created: {gte: window_start, lte: window_end},
  limit: 100
).auto_paging_each do |session|
  next unless session.metadata && session.metadata["event"] == EVENT_KEY
  sessions << session
end

puts "Sessions matched: #{sessions.size}"

# ------------------------------------------------------------
# Group line items by product + price nickname
# ------------------------------------------------------------

totals = Hash.new { |h, k| h[k] = {count: 0, gross_cents: 0, charge_count: 0} }
csv_rows = []
shoutouts = []

sessions.each do |session|
  product_seen_in_session = {}
  next unless session.line_items&.data

  shoutout_message = nil
  shoutout_from = nil
  if session.custom_fields&.any?
    message_field = session.custom_fields.find { |f| f.key == "shoutout_message" }
    from_field = session.custom_fields.find { |f| f.key == "shoutout_from" }
    shoutout_message = message_field&.text&.value
    shoutout_from = from_field&.text&.value
  end

  session.line_items.data.each do |li|
    product_name = li.description || "Unknown product"
    tier_label = li.price.nickname || "default"
    key = [product_name, tier_label]

    totals[key][:count] += li.quantity
    totals[key][:gross_cents] += li.amount_total

    # Each Checkout Session is one charge, but it may have multiple line items.
    # Count the charge once per product within the session for fee estimation.
    unless product_seen_in_session[key]
      totals[key][:charge_count] += 1
      product_seen_in_session[key] = true
    end

    is_shoutout = (session.metadata["type"] == "shout_out")
    if is_shoutout && shoutout_message
      shoutouts << {
        created_at: Time.at(session.created),
        from: shoutout_from,
        from_email: session.customer_details&.email,
        from_name: session.customer_details&.name,
        quantity: li.quantity,
        amount: li.amount_total,
        message: shoutout_message
      }
    end

    csv_rows << {
      session_id: session.id,
      customer_email: session.customer_details&.email,
      created_at: Time.at(session.created).iso8601,
      product: product_name,
      tier: tier_label,
      quantity: li.quantity,
      amount_total_cents: li.amount_total,
      amount_total: dollars(li.amount_total),
      shoutout_from: is_shoutout ? shoutout_from : nil,
      shoutout_message: is_shoutout ? shoutout_message : nil
    }
  end
end

# ------------------------------------------------------------
# Print summary
# ------------------------------------------------------------

puts
puts "=" * 64
puts "POST-EVENT REPORT  -  #{EVENT_KEY}  (#{mode})"
puts "=" * 64

if totals.empty?
  puts "\nNo matching sessions found. Things to check:"
  puts "  - EVENT_KEY in this script matches metadata.event from setup script"
  puts "  - Date window covers your actual sale dates"
  puts "  - You are using the correct Stripe mode (live vs test)"
  exit 0
end

grand_count = 0
grand_gross_cents = 0
grand_charges = 0

totals.sort_by { |key, _| key }.each do |(product, tier), data|
  puts
  puts "#{product}  |  #{tier}"
  puts "  Items sold:     #{data[:count]}"
  puts "  Gross revenue:  #{dollars(data[:gross_cents])}"
  grand_count += data[:count]
  grand_gross_cents += data[:gross_cents]
  grand_charges += data[:charge_count]
end

estimated_fees_cents = (grand_gross_cents * STRIPE_PERCENT_FEE).round + (STRIPE_FIXED_FEE_CENTS * sessions.size)
net_cents = grand_gross_cents - estimated_fees_cents

puts
puts "-" * 64
puts "GRAND TOTAL"
puts "  Items sold:     #{grand_count}"
puts "  Sessions:       #{sessions.size}"
puts "  Gross revenue:  #{dollars(grand_gross_cents)}"
puts "  Est. Stripe fees (~#{(STRIPE_PERCENT_FEE * 100).round(1)}% + $#{STRIPE_FIXED_FEE_CENTS / 100.0} per charge):  #{dollars(estimated_fees_cents)}"
puts "  Est. net:       #{dollars(net_cents)}"
puts
puts "Note: Fees are estimated client-side. The dashboard's"
puts "      Reports -> Balance summary shows actual fees and payouts."

# ------------------------------------------------------------
# Shout-out messages (for reading at the event)
# ------------------------------------------------------------

if shoutouts.any?
  puts
  puts "=" * 64
  puts "SHOUT-OUTS TO READ  (#{shoutouts.size})"
  puts "=" * 64

  shoutouts.sort_by { |s| s[:created_at] }.each_with_index do |s, i|
    from = if s[:from] && !s[:from].strip.empty?
      s[:from].strip
    elsif s[:from_name] && !s[:from_name].strip.empty?
      s[:from_name].strip
    else
      "Anonymous"
    end
    puts
    puts "##{i + 1}  #{s[:created_at].strftime("%b %-d, %-l:%M %p")}  -  From: #{from}#{"  (x#{s[:quantity]})" if s[:quantity] > 1}"
    puts "    #{s[:message]}"
  end
end

# ------------------------------------------------------------
# Optional CSV export
# ------------------------------------------------------------

if options[:csv_path]
  CSV.open(options[:csv_path], "w") do |csv|
    csv << csv_rows.first.keys
    csv_rows.each { |row| csv << row.values }
  end
  puts
  puts "Wrote #{csv_rows.size} line items to #{options[:csv_path]}"
end
