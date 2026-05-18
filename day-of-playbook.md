# Stage & Screen - Day-of Playbook
**Sunday, May 17, 2026  |  Gene Leahy Mall Performance Pavilion**

A checklist and reference for running raffle tickets and shout-outs at the concert.

---

## Saturday Night (the night before)

### Print and Pack

- [ ] **QR code signs (large, 8.5x11 or bigger).** From the Stripe dashboard, open each live Payment Link and click "QR code" -> download. Print one per sign:
  - $6 single raffle ticket
  - $25 five-pack raffle tickets
  - $55 Arm Pull
  - $10 shout-out
- [ ] **Backup small QR cards** for the raffle table (business-card sized works) so people can scan up close without crowding the sign.
- [ ] **Print tonight's existing shout-outs** as backup:
  ```bash
  cd path/to/nonprofit-stripe-event-scripts
  export STRIPE_API_KEY=sk_live_yourlivekey
  ruby print_shoutouts.rb --print > shoutouts-saturday-night.txt
  ```
  Open `shoutouts-saturday-night.txt` and print it. This is your backup if wifi/data fails day-of.
- [ ] **Physical raffle tickets** (roll), tear-off receipts, a tickets-sold tally sheet
- [ ] **Cash box + cash float** ($50-100 in small bills/coins) for in-person cash sales
- [ ] **Sharpie + index cards** for last-minute signage
- [ ] **Power**: laptop charger, phone charger, portable battery pack

### Tech Prep

- [ ] **Test phone hotspot.** iPhone: Settings -> Personal Hotspot -> Allow Others to Join. Note the password. Connect your laptop to it and verify it works.
- [ ] **Pre-load Stripe dashboard** in your laptop browser while you have wifi at home. https://dashboard.stripe.com/payments
- [ ] **Test the scripts** one more time with your live key tonight:
  ```bash
  export STRIPE_API_KEY=sk_live_yourlivekey
  ruby print_shoutouts.rb --totals
  ```
  Should print current totals. Confirms the script and your key work in live mode.

---

## Sunday Morning (day of)

- [ ] **Top off hotspot device** (charge phone)
- [ ] **Bring everything from the night-before list**
- [ ] **One last shout-outs print** before leaving home (use the home wifi while you have it):
  ```bash
  ruby print_shoutouts.rb --print > shoutouts-morning.txt
  ```

---

## On-Site Setup (arrive ~4:00 PM, raffle opens 5:00 PM)

### Raffle Table Layout

```
+----------------------------------------------------+
|                                                    |
|    [QR: $6]    [QR: $25]    [QR: $55 ARM PULL]    |
|                                                    |
|    [QR: $10 SHOUT-OUT]                            |
|                                                    |
|  Volunteer 1    Volunteer 2    Cash box           |
|  (scan help)    (hand tickets) (overflow)         |
|                                                    |
|  Physical raffle ticket roll, tally sheet         |
+----------------------------------------------------+
```

### Connect Laptop

1. Turn on your phone's hotspot (Settings -> Personal Hotspot -> ON)
2. Laptop wifi -> connect to your phone's hotspot name
3. Open Terminal, run:
   ```bash
   cd path/to/nonprofit-stripe-event-scripts
   export STRIPE_API_KEY=sk_live_yourlivekey
   ruby print_shoutouts.rb --totals
   ```
4. Confirm you see live totals. You're ready.

### Test One Live Transaction

Before the public arrives, have one volunteer scan a QR and make a real $6 raffle ticket purchase. This confirms:
- The QR scans correctly
- Payment goes through
- The transaction appears in Stripe dashboard
- Your hotspot is working
- Your laptop pulls the new sale via the script

If you don't want to spend the $6, do it in test mode in the morning at home using a test card.

---

## During Sales (5:00 PM - 6:00 PM and at intermission)

### Standard Donor Flow at the Table

1. **Donor walks up.** Volunteer 1 greets them, asks "Raffle tickets or shout-out?"
2. **For raffle:** Volunteer 1 explains the options ($6 / $25 for 5 / $55 Arm Pull) and points to the matching QR sign. Donor scans on their own phone.
3. **For shout-out:** Volunteer 1 points to the shout-out QR sign and reminds them they'll type their message and (optional) name on the checkout page.
4. **Donor pays on their phone.** Stripe checkout opens in their browser, they pay with card or Apple Pay/Google Pay.
5. **Donor shows confirmation.** Stripe shows a "Thank you" page after payment.
6. **Volunteer 2 hands them their raffle tickets** (count out by hand: 1, 5, or arm pull = literal length of their arm).
7. **Tally sheet:** Volunteer 2 marks one tick for whatever was sold.

### If a Donor Has Trouble

| Problem | Solution |
|---|---|
| QR won't scan | Show them the small backup QR cards. If still failing, type the Payment Link URL on their phone directly (have a printed copy of the URLs handy). |
| No phone / forgot phone | Take cash, mark the cash box, note on tally sheet. Issue raffle tickets. Reconcile later. |
| Phone has no data | Offer to share your phone hotspot password OR offer cash option. |
| Card declined | Suggest a different card or cash. Don't troubleshoot at the table - move on, keep the line moving. |
| Wants a receipt | The Stripe confirmation email IS the receipt. They'll get it at the email they entered. |
| Wants to be tax-deductible | Tell them yes (assuming Orchestra Omaha is 501(c)(3)), but their Stripe receipt is enough for amounts under $250. For larger gifts, they can email you for a formal acknowledgment letter. |

### Checking Sales Mid-Event

You can check totals anytime from your laptop:

```bash
ruby print_shoutouts.rb --totals
```

Prints:
```
RUNNING TOTALS
  Raffle tickets sold:  47    Revenue: $235.00
  Shout-outs sold:      18    Revenue: $180.00
  TOTAL RAISED:         $415.00    (62 sessions)
```

Or watch it live (updates every 30 seconds, useful for someone on the laptop):

```bash
ruby print_shoutouts.rb --watch
```

Press `Ctrl+C` to stop the watch.

---

## Before the Concert (6:00 PM)

### Print the Final Shout-Outs List

About 15 minutes before downbeat:

```bash
ruby print_shoutouts.rb > shoutouts-final.txt
```

Hand the printout (or open it on a tablet) to whoever is reading from the stage. The script sorts by purchase time so they read in roughly the order they were bought.

You can also have someone keep refreshing during intermission for any last-minute shout-outs that come in.

---

## During the Concert

- **Volunteer at raffle table stays through intermission** for late buyers
- **Whoever announces shout-outs** reads from the printout. If extra shout-outs come in during the concert, they can be batched and read at intermission or before the last piece.
- **For announcing running totals on stage** ("we've raised $X tonight!"):
  ```bash
  ruby print_shoutouts.rb --totals
  ```
  Round to a friendly number when announcing.

---

## After the Concert (May 17 night or May 18)

- [ ] **Reconcile cash sales** against the tally sheet
- [ ] **Run final report:**
  ```bash
  ruby post_event_report.rb > final-report.txt
  ruby post_event_report.rb --csv final-report.csv
  ```
- [ ] **Send final report to treasurer** with cash totals added in
- [ ] **Stripe payout:** Stripe deposits to your bank account on a rolling basis (usually 2 business days after the charge). Check Dashboard -> Balance to see incoming payouts.
- [ ] **Thank-you emails** to donors are automatic via Stripe receipts, but consider a separate "thanks for supporting Stage & Screen!" social post the next day
- [ ] **Archive products in Stripe** if you want a clean slate for next year (optional). Products -> click product -> Archive.

---

## Emergency / Fallback

### If your laptop or hotspot completely fails

- All donor transactions still work (they're on the donor's phone, hitting Stripe directly)
- You just can't pull the shout-out messages during the event
- Backup plan: have whoever's reading say "we're collecting shout-outs all night, we'll read the next batch at intermission" and check messages when you're back online

### If Stripe goes down (extremely rare)

- Switch to cash-only sales at the table
- Take down donor name + intended shout-out on paper
- Process digital purchases the next day if cards are involved
- This is the "break glass" scenario; very unlikely

### Key URLs to bookmark on your laptop

- Stripe Dashboard: https://dashboard.stripe.com/payments
- Live Payment Links: Stripe Dashboard -> Products -> Payment Links
- Live shout-out submissions: Stripe Dashboard -> Payments (click any to see custom fields)

---

## Volunteer Roles

| Role | Time block | Job |
|---|---|---|
| Raffle Table Lead | 4:30 PM - intermission | Owns the table. Greets, explains, hands physical tickets. |
| Raffle Table Helper | 5:00 PM - 6:00 PM | Cash box, scan help, tally sheet |
| Tech/Laptop Watch | 5:00 PM - intermission | Runs `--watch` mode, screenshots/prints shout-outs in waves, troubleshoots wifi/QR issues |
| Stage Announcer | During concert | Reads shout-outs from the printed list |

If you only have 2 volunteers, combine Raffle Lead + Helper. The Tech/Laptop person can be remote (a board member at home with the laptop) and text/email you the running totals.

---

## Command Quick Reference

```bash
# Setup (one time per Terminal session)
cd path/to/nonprofit-stripe-event-scripts
export STRIPE_API_KEY=sk_live_yourlivekey

# Get current totals only (fast)
ruby print_shoutouts.rb --totals

# Get all shout-outs to read (text on screen)
ruby print_shoutouts.rb

# Get all shout-outs and save to file
ruby print_shoutouts.rb > shoutouts.txt

# Get all shout-outs with page breaks (for printing one-per-page)
ruby print_shoutouts.rb --print > shoutouts-print.txt

# Auto-refresh every 30 seconds (Ctrl+C to stop)
ruby print_shoutouts.rb --watch

# Auto-refresh every 60 seconds
ruby print_shoutouts.rb --watch 60

# Full post-event report
ruby post_event_report.rb
ruby post_event_report.rb --csv report.csv
```

---

## Final Sanity Check (Saturday night before bed)

- [ ] Live Stripe key works (`ruby print_shoutouts.rb --totals` shows current numbers)
- [ ] At least 4 QR signs printed
- [ ] Backup shout-outs printed
- [ ] Phone hotspot tested
- [ ] Cash float counted
- [ ] All volunteers confirmed for tomorrow
- [ ] Laptop charged + charger packed
- [ ] You know where the venue is and the load-in time

Good luck! You've got this.
