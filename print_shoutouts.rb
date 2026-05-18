#!/usr/bin/env ruby
# frozen_string_literal: true

# Orchestra Omaha - Print Shout-Outs
#
# Pulls all completed shout-out purchases from Stripe and prints them in a
# format optimized for reading aloud at the concert (or printing on paper).
#
# Usage
#   export STRIPE_API_KEY=sk_live_...
#   ruby print_shoutouts.rb                       # screen output
#   ruby print_shoutouts.rb --print               # one shout-out per page
#   ruby print_shoutouts.rb > shoutouts.txt       # save to file
#
# Options
#   --print       Insert form-feed page breaks between shout-outs so each
#                 prints on its own page. Useful with `lpr shoutouts.txt`
#                 or printing the file from a text editor.

require "stripe"
require "date"
require "optparse"

# ============================================================
# CONFIG
# ============================================================

EVENT_KEY = "stage_and_screen_2026"
START_DATE = Date.parse("2026-04-15")
END_DATE = Date.parse("2026-05-31")

# ============================================================

options = {print_mode: false, watch_seconds: nil, totals_only: false}
OptionParser.new do |opts|
  opts.banner = "Usage: ruby print_shoutouts.rb [--print] [--watch SECONDS] [--totals]"
  opts.on("--print", "Page breaks between shout-outs (for printing)") { options[:print_mode] = true }
  opts.on("--watch [SECONDS]", Integer, "Re-poll Stripe every SECONDS (default 30)") { |s| options[:watch_seconds] = s || 30 }
  opts.on("--totals", "Print revenue + shout-out count only (no messages)") { options[:totals_only] = true }
end.parse!

Stripe.api_key = ENV.fetch("STRIPE_API_KEY") do
  abort "ERROR: STRIPE_API_KEY environment variable not set."
end

mode = Stripe.api_key.start_with?("sk_test_") ? "TEST" : "LIVE"

window_start = START_DATE.to_time.to_i
window_end = (END_DATE + 1).to_time.to_i - 1

def fetch_event_data(window_start, window_end)
  shoutouts = []
  revenue_by_type = Hash.new(0)
  count_by_type = Hash.new(0)
  session_count = 0

  Stripe::Checkout::Session.list(
    expand: ["data.line_items"],
    status: "complete",
    created: {gte: window_start, lte: window_end},
    limit: 100
  ).auto_paging_each do |session|
    next unless session.metadata && session.metadata["event"] == EVENT_KEY
    type = session.metadata["type"]

    session_count += 1
    session.line_items&.data&.each do |li|
      revenue_by_type[type] += li.amount_total
      count_by_type[type] += li.quantity
    end

    next unless type == "shout_out"
    next unless session.custom_fields&.any?

    message_field = session.custom_fields.find { |f| f.key == "shoutout_message" }
    from_field = session.custom_fields.find { |f| f.key == "shoutout_from" }
    message = message_field&.text&.value
    from = from_field&.text&.value
    next if message.nil? || message.strip.empty?

    quantity = session.line_items&.data&.sum { |li| li.quantity } || 1

    shoutouts << {
      created_at: Time.at(session.created),
      from: from,
      stripe_name: session.customer_details&.name,
      quantity: quantity,
      message: message.strip
    }
  end

  {shoutouts: shoutouts, revenue: revenue_by_type, counts: count_by_type, sessions: session_count}
end

def from_display_for(shoutout)
  if shoutout[:from] && !shoutout[:from].strip.empty?
    shoutout[:from].strip
  elsif shoutout[:stripe_name] && !shoutout[:stripe_name].strip.empty?
    shoutout[:stripe_name].strip
  else
    "Anonymous"
  end
end

def dollars(cents)
  format("$%.2f", cents / 100.0)
end

def render(data, mode, options)
  shoutouts = data[:shoutouts]
  revenue = data[:revenue]
  counts = data[:counts]

  total_revenue = revenue.values.sum

  out = []
  out << "=" * 64
  out << "ORCHESTRA OMAHA  -  #{EVENT_KEY}  (#{mode} mode)"
  out << "Generated:  #{Time.now.strftime("%b %-d, %Y at %-l:%M:%S %p")}"
  out << "=" * 64
  out << ""
  out << "RUNNING TOTALS"
  out << "  Raffle tickets sold:  #{counts["raffle_ticket"]}    Revenue: #{dollars(revenue["raffle_ticket"])}"
  out << "  Shout-outs sold:      #{counts["shout_out"]}    Revenue: #{dollars(revenue["shout_out"])}"
  out << "  TOTAL RAISED:         #{dollars(total_revenue)}    (#{data[:sessions]} sessions)"
  out << ""

  return out.join("\n") if options[:totals_only]

  if shoutouts.empty?
    out << "No shout-out messages yet."
    return out.join("\n")
  end

  out << "=" * 64
  out << "SHOUT-OUTS  -  #{shoutouts.size} total"
  out << "=" * 64

  shoutouts.sort_by { |s| s[:created_at] }.each_with_index do |s, i|
    out << "\f" if options[:print_mode] && i.positive?

    from_display = from_display_for(s)
    qty_note = (s[:quantity] > 1) ? "  (paid for #{s[:quantity]} shout-outs)" : ""

    out << ""
    out << "-" * 64
    out << "##{i + 1}#{qty_note}  -  #{s[:created_at].strftime("%-l:%M %p")}"
    out << "-" * 64
    out << ""
    out << "FROM:     #{from_display}"
    out << ""
    out << "MESSAGE:"
    out << ""
    s[:message].each_line { |line| out << "  #{line.chomp}" }
    out << ""
  end

  out << ""
  out << "=" * 64
  out << "End of shout-outs.  Read time estimate: ~#{shoutouts.size * 20} seconds at 20s each."
  out.join("\n")
end

loop do
  data = fetch_event_data(window_start, window_end)
  if options[:watch_seconds]
    print "\e[2J\e[H" # clear screen
  end
  puts render(data, mode, options)
  break unless options[:watch_seconds]
  sleep(options[:watch_seconds])
end
