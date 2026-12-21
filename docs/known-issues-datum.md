---
author:
- Claude
- Rik Kabel
title: Known issues: datum
date: 2026-12-21
lang: en-US
whitespace: medium
layout: |
  width=middle,backspace=1.5in,cutspace=1.5in, |
  height=middle,topspace=0.75in,bottomspace=0.75in
mainfont: libertinus sans
linesize: 13.5pt
fontsize: 11pt
pagenumbering: location=margin
...

datum's own issues: its hardware, Gaze (face login), and what only its
config has. What both hosts share is in `docs/known-issues.md`. As there,
entries point at the comments that hold the full reasoning.

From datum-config's KNOWN-ISSUES.md (last reviewed there 2026-11-08,
plus later additions), moved here when datum's config merged into this
repo (2026-12-21). datum has no working copy of the repo since: it is
deployed from nostrum (`deploy-datum`, `modules/nixos/deploy-host.nix`).

Last reviewed: 2026-12-21 (the move; line anchors dropped, paths renamed:
`dgpu.nix` is now `dgpu-mx150.nix`).

## 1. Hardware under observation

### Replacement battery: garbled gauge readings, two shutdowns on battery
- **Status (2026-11-07):** replaced by the BTI YB06XL; see the next
  subsection. What follows is the record of the failed pack.
- **Background:** HP "Primary" pack, 83.9 Wh (7264 mAh, 3S, design minimum
  11.55 V). Fitted 2026-10-16, along with the AX210 card. It reports
  `charge_full` exactly equal to its design capacity and a cycle count of
  0, and has no serial number. (The BTI pack reports exactly the same, so
  on this laptop these values come from HP's firmware, not the pack, and
  say nothing about it; see below.)
- **2026-10-17:** during a deliberate discharge test, the machine lost
  power at about 17:23, around an hour after being unplugged. There was no
  shutdown sequence. The log just stops, and the next boot found the
  journal "uncleanly shut down".
- **What the data shows** (upower history):
  - steady discharge from 99% at 17:02 to 92% at 17:21, at 15–21 W
    (peak 32 W)
  - voltage a healthy 12.3–12.4 V up to the last sample (17:22:38), far
    from the 11.55 V cutoff
  - the charge reading jumped around in the 15 minutes before the cut:
    22% (17:08), 42% (17:17), 100% (17:18), one 0 W rate sample, then
    92 → 83% in 90 s
- **2026-10-18:** a second discharge test, logged with the first version
  of the logger below (`battery-2026-10-18-1254.log`). Unplugged at about 12:55, at 30–35 W.
  This time it was a clean shutdown: at 12:59:55 upowerd asked logind to
  power off, because a reading of 2% (12:59:35) had crossed its
  `PercentageAction=2`. The configured `CriticalPowerAction=HybridSleep`
  fell back to power-off.
  - The real state throughout: about 97%, 12.22–12.25 V.
  - Garbled reads came every few seconds from about two minutes in:
    charge 111% (8032 mAh, more than the pack's capacity), 44–50% and 2%;
    voltage 65.53 V (0xFFFF, all bits set), 50.7, 32.7 and 16.1 V; rate
    0.4 W and 190 W.
  - On AC beforehand the readings were stable ("Full", 100%, 12.95 V),
    but that was only three samples.
  - The logger stopped by itself at 12:57:51, two minutes before the
    shutdown; nobody was at the laptop. An empty read wouldn't have
    stopped it (zsh makes it 0), so most likely a read from the battery
    blocked and never returned. The kernel logged nothing about it, and
    upower kept getting answers. The logger has been reworked so the next
    run shows which read it was.
- **2026-10-18, afternoon:** a third test, with the reworked logger. On
  battery from 14:55 to 15:06 at 15–34 W (average 19.5 W), then 34
  minutes on AC. No shutdown, and no read hung or failed.
  - The real state on battery: 100% down to 96%, voltage falling
    smoothly from 12.98 to 12.38 V.
  - Garbled reads from about five minutes in, mostly between the
    logger's samples. Upower recorded 100% (15:00:09 and 15:01:35, at a
    real 98%), 90% (15:00:31, also in the log, while the charge field
    said 98%) and 22% (15:04:38). The log also has one current of
    0.09 A (15:04:45) among steady 1.3–2.7 A.
  - On AC (15:06–15:40, about 205 samples): clean. The percentage rose
    96 → 100% one point at a time, voltage 12.79–13.01 V, charge
    6976 → 7232 mAh, then a 0.25 A trickle near full.
- **2026-10-18, connector inspection:** with the bottom cover off
  (photos taken, not in the repo):
  - The laptop's header has 12 pins, straight, evenly spaced and level,
    with clean solder joints. It's keyed by a small asymmetry at one
    end; it looks almost reversible, so don't force it.
  - The pack's plug has 12 contacts, evenly recessed, with no
    darkening or melting. Probably 4 red (+), 4 black (−) and 4 signal
    wires (green, white, grey, yellow: SMBus clock and data, and likely
    temperature and presence). The wires enter the housing through a
    hand-applied blob of glue, typical of aftermarket packs.
  - One pin was slightly bent; it had still been inserting properly.
    Rik straightened it and reseated the plug.
- **2026-10-18, after the reseat:** unplugged at about 16:42; no
  change. Upower recorded false readings from three minutes in: 100%
  (16:45:30, 16:48:46, 16:54:20, 16:57:26) and 4% (16:45:34), while
  the real charge fell smoothly 99 → 94% at about 12.5 V. The log
  (`battery-2026-10-18-1641.log`) had no `ERR` entries.
- **2026-10-23: two more hard cuts.** After five days on the HP brick,
  Rik moved rooms and plugged into an Anker USB-C charger (the 65 W one,
  though at first it was taken for the 140 W; see the correction below),
  with nothing else plugged into it. The laptop's charging LED lit, but upower says the pack
  discharged the whole time, at 16–30 W
  (the full system load), so the laptop wasn't running on USB-C power at
  all. Not logger-run; reconstructed from upower history and the journal.
  - 12:13:41 unplugged from the brick. Within 12 s a false 3% (real 98%);
    that's the "battery at 3%" warning Rik saw.
  - 12:14–13:08: the real charge fell smoothly 98 → 79%, with the usual
    false readings in between (100%, 3%, 8%, 19–21%, 36–37%, 71–75%;
    rates of 0, 0.4 and 97–188 W).
  - About 13:08:40: **hard cut** at a real ~79%. The journal stops, with
    no shutdown sequence.
  - 13:09:46: booted on battery (`ADP1` off-line) and cut again after
    **44 s**, also with no shutdown sequence.
  - 14:31: booted on the brick, charging normally (93 → 96%, rate
    tapering 10.9 → 6.9 W, no false readings).
  - Still consistent: every false reading and every cut has come while
    the pack supplies the power. The new part is that the hard cuts
    repeat, at about 80% real charge, once within a minute of booting.
    That's the pack's protection cutting the output, not upower reacting
    to a false reading.
  - The real discharge matches upower's rate (19% of 84 Wh in 55 min is
    about 17 W), so the charger supplied little or nothing, even though
    the LED meant the EC had seen it. `ADP1` read off-line at the
    13:09:46 boot, and the kernel logged no UCSI/Type-C events at
    plug-in. Not output sharing: the laptop was the only device on the
    charger. The cause is open. In rough order of likelihood:
    1. The PD negotiation landed on a low contract, 5 V, or failed. Some
       HP firmware won't take power from a non-HP source, or caps it,
       usually with a boot-time "low power adapter" warning.
    2. The cable: a non-e-marked cable limits the contract to 3 A, and
       some cables are charge-only at low power.
    3. The port: only one of the two Type-C ports may accept power.
    4. The bad pack: if the EC reads false battery data, it may refuse
       or throttle charging from a source it trusts less than the HP
       brick.
  - **Correction, same day:** the charger was actually Rik's 65 W Anker
    (the 140 W had been swapped with it by mistake). Retested on it at
    15:03, alone on the charger: `ADP1` online, battery charging, and the
    state held at charging (1) through an `nh os switch` (about
    15:05–15:09; a short build, so a light test). UCSI read
    `VOLTAGE_MAX=5000000`, `CURRENT_MAX=3000000`, `CURRENT_NOW=3250000`.
    3.25 A is the 20 V current of a 65 W source and a 5 V contract can't
    exceed 3 A, so the contract is most likely 20 V / 65 W and UCSI's
    voltage fields are unreliable on this machine.
  - **Then a spontaneous dropout:** at 15:10:27, 90 s after the build,
    with nothing touched, the supply dropped on the SS + bolt port.
    Discharging at 15–20 W until Rik replugged at about 15:12:53. The
    journal logged nothing at all.
  - **Port and wiggle test** (logger below, 5 s samples:
    `charger-2026-10-23-1525.log` and `-1718.log` in ~/Projects/datum).
    UCSI maps the ports: `USBC000:002` is the SS + bolt port, `001` the
    bolt-only one.
    - SS + bolt: about an hour hands-off (15:19–16:14), then the cable
      wiggled at both ends. Clean.
    - Bolt-only: about an hour hands-off (16:15–17:18), then wiggled.
      Clean. A second hour (17:18–18:17) was clean apart from one
      sample at 18:13:31, when Rik knocked the plug out by accident;
      the wiggles after he reconnected were clean.
    - Upower's history, which records state changes as they happen,
      agrees. No failed reads.
  - **Conclusion:** both ports charge, and the cable isn't loose at
    either end. The dropouts are intermittent and silent (no kernel
    event), and the test couldn't reproduce them. Cable, charger and the
    laptop's input side are all still possible. With this pack an
    unnoticed dropout ends in a hard cut, so: use the HP brick when
    unattended; on USB-C, run the logger (it raises a desktop
    notification when AC goes off-line); swap the cable or try the
    140 W charger one at a time to narrow it down.
  - The logger used here:
    `/tmp/claude-1000/…/scratchpad/charger-logger.sh LOG [SECONDS]`. It
    lives in the session scratchpad, so it won't survive; make it a user
    service in the repo if it's needed again.
- **2026-10-27: two more hard cuts, then the pack stopped charging on the
  brick.** Rik started the day on USB-C, saw 45% there, and moved to the HP
  brick. Reconstructed afterwards from upower history and the journal; no
  logger ran.
  - 10:20–10:28: discharging (state 2) from 99 to 97% at about 15 W, with
    the usual false readings (89%, 22%). **Hard cut at 10:28:32**, at a
    real ~97%: the journal just stops, and the 10:29 boot found it
    "uncleanly shut down". `ADP1` read on-line at that boot.
  - 10:29–11:50: the state flipped between charging (1), discharging (2),
    fully charged (4) and pending-charge (5), mostly 5 after 10:43, yet the
    real charge fell steadily, 96 → 57%. That's about 33 Wh in 80 minutes,
    or ~25 W, the whole system load: the pack powered the laptop while the
    EC reported AC. False readings throughout (1–39%, 100%), and rate spikes
    of 94–218 W.
  - This is the **first garbling seen with AC reported present**; every
    earlier false reading came while the pack was plainly discharging. It
    fits the 10-23 picture, where the pack carried the load while the
    charger was plugged in.
  - **Hard cut at 11:49:56**, at a reported 57%: the log ends in audio DMA
    errors with no shutdown sequence, and the 12:16 boot found the journal
    "uncleanly shut down".
  - Since 12:16, on the brick (`ADP1` on-line): **not charging**. upower
    reads a flat 45%, `pending-charge`, 0 W, sysfs `status=Not charging`,
    across four boots and seven hours (still so at 19:22). The voltage sits
    at 11.38 V, 3.79 V a cell. That fits a resting pack at roughly half
    charge, and is well under the 12.2–13.0 V seen on 10-18 at 94–100%.
    The 57 → 45% step happened across the 11:50–12:16 power-off.
  - A flat value for seven hours, on AC, looks like a stuck gauge or
    charging deliberately blocked by the EC or the pack's protection
    board. Until today the brick charged it normally (10-23: 93 → 100%;
    10-25: full).
  - The charging LED is steady white. On HP laptops that usually means AC
    connected and battery full, or at least not charging; amber means
    charging. (Not checked against this model's manual.) So the EC itself
    sees nothing to charge, and isn't signalling a fault with a blinking
    LED. That points at what the pack tells the EC, such as a "fully
    charged" or "charge inhibit" status from its gauge or protection
    board, rather than at the charger or the charging circuit, even though
    the percentage the EC passes on to ACPI says 45%.
  - upower's history also holds an entry dated 11-13 (74%, 12.3 V,
    charging), two weeks in the future. It's a corrupt record, not a clock
    problem: the system clock was right.
  - **Evening battery run, a fifth hard cut.** Instead of retrying USB-C,
    Rik unplugged both the charger and the external monitor at 19:32.
    - The pack carried 17–30 W, discharging steadily. The voltage sagged
      from 11.38 V at rest to 10.97–11.19 V under load. There were false
      readings of 10% (19:35:23) and 4% (19:38:13) against a real ~44%.
    - **Hard cut at about 19:43:43**, mid-use (a launcher toggle, then
      Alt+Tab, then nothing). There was no shutdown sequence, and the next
      boot found the journal "uncleanly shut down". upower's on-disk
      history stops at 19:38:13 because it saves in batches, so the last
      few minutes were lost with the cut.
    - It wasn't empty: energy went 37.7 → 33.6 Wh (45 → 40%), matching
      about 11 minutes at ~20 W, and the cells sat around 3.7 V under
      load, far above a ~3.0 V cutoff. So the protection board cut the
      output, as on 10-23. The cuts have now come at 97%, ~80% and 40%,
      so charge level isn't the trigger.
    - While the machine was off, the white LED kept blinking slowly. A
      ~10 s hold of the power button stopped it. The meaning of a blinking
      white LED on this model isn't checked; it may be the EC flagging
      low battery or a battery error.
    - Back on the brick (boot at 19:48): still **not charging**. upower
      reads 40%, pending-charge, 0 W, and sysfs `Not charging`, with the
      LED steady white. The voltage creeps 11.31 → 11.33 V over 20
      minutes, which is a resting pack recovering, not charge going in.
      The power-button hold didn't restore charging.
  - **Status:** the pack can't run the laptop (five hard cuts at any
    charge level) and won't take a charge. A 15 s power-button hold with
    the brick unplugged (HP's hard reset) changed nothing, so the pack has
    been **disconnected inside** since the evening of 10-27.
  - **Running without a battery** (checked 21:03): it boots and runs on
    the brick alone. `BAT0` is gone, upower shows "0% (should be
    ignored)", `ADP1` is on-line, and `systemd-ac-power` says yes, so the
    nightly upgrade's battery skip doesn't trigger. No CPU cap is visible:
    max 4.0 GHz, turbo on, `max_perf_pct=100`, RAPL PL1 15 W / PL2 25 W
    (the i7-8550U's stock limits), and a 5 s all-core load averaged
    2148 MHz. There is no with-battery baseline to compare against, so
    "not throttled" is inferred from the limits being stock. Any power
    blip is now an instant hard power-off.
  - **The LED:** yellow while charging, white when full (Rik's
    correction). So from 12:16 the EC took the pack as *full* at 45%.
    That's the pack's gauge or protection board reporting a false "full"
    or "charge inhibit", not the charger. With no pack, the LED is simply
    white for "AC connected", so it gives no further diagnostic.
  - The removed pack sits at ~40%, a reasonable storage level. Keep it
    somewhere cool and non-flammable, check it for swelling, and recycle
    it rather than keep it.
- **2026-10-29: pack refitted, two more hard cuts on USB-C.** The pack was
  back in by the 10:07 boot (the 10:06 shutdown before it was clean). Rik
  used the laptop on USB-C in an easy chair. Reconstructed from upower
  history and the journal; no logger ran.
  - 10:07–18:35: upower recorded no change at all, a flat 40% and
    pending-charge (5), so it neither charged nor showed a discharge.
    When it moved from the brick to USB-C isn't known.
  - **Hard cut at about 18:35:40**: the journal ends mid-session (an
    umbriel DRM commit error, then nothing), and the 18:37 boot found it
    "uncleanly shut down". The pack was at 37% at that boot.
  - 18:52–19:15: discharging (2) from 37 to 31%, with the usual false
    readings (7%, 8%, 100%) in the first few minutes. That's the 10-23
    picture again: on USB-C, the pack carries the load.
  - **Hard cut at about 19:19:44**, at a real ~31%; the 19:24 boot also
    found the journal "uncleanly shut down". That's seven hard cuts in
    all.
  - Since 19:24, on the brick (`ADP1` on-line, both UCSI sources
    off-line): **still not charging**. 29%, pending-charge, 0 W, 11.16 V.
    That's below the 11.55 V design minimum, but it's the resting
    voltage, not a cutoff (3.72 V a cell).
  - **Status:** nothing has changed since 10-27: the pack neither runs the
    laptop nor charges. Rik will take it out again (brick-only) when he
    gets a chance. Until then, don't run it on USB-C, and don't unplug it
    without shutting down first.
- **Reading:** the gauge data (fuel-gauge chip in the pack → SMBus through
  the battery connector → the embedded controller → ACPI) is corrupted
  intermittently, and worse under load: it began within two minutes at
  33 W, against 15 minutes at 15–21 W the day before. 0xFFFF is a
  typical failed bus read. Suspects, in order:
  1. the pack's own gauge or protection board. (The "no serial, cycle
     count 0, full equal to design" once cited here as signs of an
     aftermarket pack turned out to be HP's firmware: the BTI pack
     reports the same.)
  2. the battery connector or its seating.
  3. the laptop side: the embedded controller, the SMBus lines or the
     charging circuit.

  The 10-17 hard cut (no shutdown sequence) is a second symptom that bad
  reads alone don't explain. A real loss of power fits the pack's
  protection tripping, or the connector, better than a board fault.
- **Next:** separate the pack from the laptop.
  1. ~~Run the logger on AC for half an hour.~~ Done 10-18: clean. So
     far every garbled read has come while the pack supplies the power,
     which points away from a constant fault on the data lines and toward
     something under discharge: the pack's gauge or protection board, or
     a contact that fails under current. One run is not proof.
  2. ~~Reseat the connector, check its pins, repeat the discharge
     test.~~ Done 10-18: nothing visibly wrong on either side, and the
     garbled reads continued. That leaves the pack's gauge or
     protection board as the main suspect.
  3. If it still garbles, return this pack to the seller.
  4. ~~Buy a replacement against HP's battery code and spare-part number
     from the manual, not just "fits Spectre x360 15": 3-cell, 11.55 V,
     about 84 Wh. Distrust much higher claimed capacity. Prefer a stated
     warranty and a return window of 30 days or more, and reviews that
     mention the charge reading and sudden shutdowns, not just runtime.~~
     Chosen 2026-10-27: **BTI `YB06XLBTI`** from **ProVantage**. Returns
     within 30 days, "100% satisfaction or defective", by mail. Ship
     date given as **2026-11-21**; the window runs from delivery. Notes
     from choosing it:
     - The 15-ch takes **YB06XL**. KB06XL is the older 15-bl pack.
       Listings give HP's YB06XL spares as `926372-855`, `928427-271`,
       `HSTNN-DB8H` and `TPN-Q200` (among others); check them against the
       removed pack's label.
     - BTI (now distributed by Origin Storage) sells to business IT
       buyers, and is an honestly labelled compatible pack from an
       accountable US channel. Its claim of grade-A Japanese/Korean cells
       is the vendor's own.
     - Rejected: reliablelaptopparts.com, $64.99 "Brand New Genuine
       Original HP". Its contact page lists a Shenzhen factory, a Chinese
       phone number and a Gmail address, there's no HP spare number or
       date, and it's far too cheap for genuine discontinued stock: an
       aftermarket pack with an HP label, the same profile as the pack
       that failed. Also passed over: Micro Center (same BTI pack, but
       returns in store only, at Cambridge) and LaptopBatteryExpress
       "Xtend" ($145.90, claimed Samsung cells, 2-year warranty, Digital
       Day Inc., Ohio). Xtend is legitimate, but the cell claim can't be
       verified.
     - Genuine HP new old stock would be made around 2019–21. Shelf-aged
       packs may be at 80–90% capacity, or locked out if they sat drained.
  5. Acceptance-test it within the return window. Keep the box, note the
     delivery date, and test in the first week:
     - ~~Before use, record what the pack reports (`manufacturer`,
       `model_name`, `serial_number`, `cycle_count`, `charge_full` vs
       `charge_full_design`) and treat a serial and full < design as good
       signs.~~ Wrong for this laptop (found 2026-11-07): HP's firmware
       fills these in. Every pack reads "HP", "Primary", no serial, 0
       cycles, full = design, so they can't tell packs apart. Check the
       label instead, and judge the pack by how it charges and
       discharges.
     - Charge to full on the brick. The LED should go yellow, then white,
       with upower showing `charging`, a positive rate and a rising
       voltage.
     - A 1–2 hour discharge, with the logger under "Discharge test", and
       upower's history checked afterwards for jumps (the logger misses
       readings between samples). Any false reading or cut is grounds to
       return it as defective.
     - If a reputable pack garbles too, suspect the laptop side.
- **Pack history:** this laptop's battery has been replaced several
  times.
  - The old pack (itself the second or third) is worn out. It holds
    only a surface charge and goes from 98% to 0% in seconds under load,
    so it's no use for a comparison test. At most it could show, on AC,
    whether a different pack also reads garbage. Don't refit it if it's
    swollen.
  - The first replacement worked for less than a day. Left on and
    unplugged overnight, it was at 6% in the morning and after that
    wouldn't take a charge. That fits a protection board locking out
    after a deep discharge, common in cheap packs.
  - This pack is the second replacement. It charges normally, so the
    laptop's charging circuit isn't simply dead. Both replacements went
    through the same connector and EC, though, so the inspection in
    step 2 matters.
  - HP discontinued this battery over a year ago and new old stock
    can't be found. The more reputable third-party packs cost about
    three times what this one did.
- **Meanwhile:** treat the pack as unusable on battery (revised
  2026-10-23, after two hard cuts in a row at ~80%). Keep datum 15 on the
  HP brick. A clean shutdown, from upower's critical action firing on a
  false reading of 2% or below, is the good outcome now; the hard cuts
  risk the btrfs filesystem and whatever is open. Watch the pack for
  swelling or heat, and replace it rather than settling for
  semi-portable use. Since 2026-10-27 the pack doesn't charge on the
  brick either, so it can't bridge even a brief power loss; any blip at
  the wall or the plug is likely to end in a hard cut. From that evening
  it was disconnected, and datum 15 ran on the brick alone. Refitted
  2026-10-29, it cut out twice more on USB-C (above) and still doesn't
  charge, so it comes out again until the BTI pack arrives (ships
  2026-11-21). Shut down before unplugging.

### BTI YB06XL pack: accepted 2026-11-08 (return window to 2026-12-07)
- **Arrived 2026-11-07**, two weeks ahead of the quoted ship date, so the
  30-day window runs to about **2026-12-07**.
- **Label:** BTI YB06XL, regulatory model HSTNN-DB8H, 11.55 V, 84.08 Wh
  (nominal 7280 mAh), serial `905QE03462010505`, assembled in China.
  Photos: `~/Dropbox/PXL_20261107_222232822.MP.jpg` (whole pack) and
  `~/Dropbox/PXL_20261107_222245732.MP.jpg` (serial label).
- **Visual:** flat. A raised ridge runs evenly along the lower edge of
  every cell, which fits a pouch cell's sealed edge under the wrap, not
  swelling (Rik has handled swollen packs, and this looks nothing like
  one). The wrap is creased at one corner where it folds over that ridge.
- **What Linux sees:** "HP" / "Primary", no serial, 0 cycles, full =
  design = 7264 mAh. That's identical to the failed pack, so these values
  come from HP's firmware, not the pack (see the corrected step 5 above).
  After the first full discharge they read full = design = 7072 mAh: the
  gauge relearned its capacity, and the firmware reports that as
  "design" too.
- **Arrival:** 33% charge, 11.13 V while the laptop drew about 3 A booting
  on battery. No garbled readings.
- **Charging (2026-11-07): good.** On the HP brick: `Charging`, 2.83 A
  (about 33 W), orange LED. The failed pack sat at pending-charge. On the
  65 W Anker USB-C charger (the 10-23/10-29 one), **both ports** charge at
  the same 2.83 A. Moving the cable between ports showed a 5 s gap while
  the laptop and charger negotiated, then a 97 mA trickle, then full
  current. So USB-C works with a good pack. (UCSI's `voltage_now` read
  0 V while charging, as unreliable as on 10-23.)
- **2026-11-08, loose USB-C connection:** while charging for test 2 on
  the Anker charger, port `002`, something in the chain was loose: one
  end of the cable, or the charger in the wall; Rik couldn't tell which.
  From upower's history: real charging at 32.7 W to 57% by 09:20; brief
  source changes at 09:31 and 09:35–09:40 (on battery, about 8 W); then
  **09:40–11:34 labelled "charging" while the pack actually drained at
  about 10 W**, 57 → 32%, 11.51 → 10.79 V; after reseating at 11:34, real
  charging again at about 25 W. An `hp_wmi` event (`event_id 131073`)
  marks each source change in the kernel log. The weak phase fits a
  half-seated connection that kept a 5 V contract (or none) but no PD.
  The pack read sanely throughout.
  - **This weakens the earlier conclusion** that the failed pack caused
    the 10-23/10-29 "plugged in but discharging". A loose connection
    gives the same picture with a good pack, so either explanation fits
    those dates. What 10-23/10-29 had and today didn't: state 2
    (discharging) rather than "charging", and hard cuts, which still
    point at the failed pack.
  - Use the brick for discharge tests, so a USB-C fault can't mix with
    the battery results. If USB-C drops out again with everything
    visibly tight, reopen this.
  - Then on the HP brick (11:42) it charged at a steady **0.387 A**
    (about 4 W) instead of 2.83 A, with no kernel message. Reseating
    the brick at both ends (11:46) brought back 2.83 A at once. That
    fits HP's adapter-ID pin (the barrel's centre pin) not making
    contact, so the EC treats the adapter as low-wattage and limits the
    charge. If charging is ever slow on the brick, reseat it first.
- **Discharge test 1 (2026-11-07 19:46 → 2026-11-08 02:13):**
  `~/Projects/datum/battery-2026-11-07-1946.log`, 2305 samples, no read
  errors. The percentage fell one point at a time from 100 to 9. It ran
  6 h 27 min at about 11 W on average, with heavy-load spells around
  2.6 A, and delivered about 73 Wh (87% of the 84 Wh label).

  | Charge | Voltage | Per cell | Load |
  |---|---|---|---|
  | 100% | 13.02 V | 4.34 V | on AC |
  | 90% | 12.37 V | 4.12 V | 1.2 A |
  | 50% | 10.93 V | 3.64 V | 0.8 A |
  | 30% | 10.62 V | 3.54 V | 0.8 A |
  | 10% | 9.75 V | 3.25 V | 0.9 A |
  | 6% | 9.36 V | 3.12 V | 0.9 A |
  | 3% | 8.96 V | 2.99 V | 2.9 A |

  - **Hard cut at 02:13:32, at a reported 3%.** The last two samples: 6%,
    9.36 V, 0.92 A, then 3%, 8.96 V, 2.87 A, then nothing. The load jump
    pulled the cells to about 3.0 V each, and the pack's protection cut
    the power before upower's 2% action could fire. The journal ends at
    02:12:07 (it lost the last 85 s), and the 08:02 boot found it
    "uncleanly shut down". No btrfs errors in the journal afterwards.
  - The gauge read high near empty: 9 → 7 and 6 → 3 were its last steps.
    On a first cycle that's common. It started out assuming 7264 mAh and
    has now measured 7072.
  - **Not the failed pack's fault pattern:** no garbled readings at all,
    and the cut came at the true bottom of the charge, not at 30–80%.
  - ~~**Open question:** the voltage ran low the whole way down. The
    average was about 10.3 V against 11.55 V nominal.~~ That average was
    wrong. Summed from the log (voltage over every discharging sample) it
    is 11.09 V, normal for a 11.55 V pack under load. Withdrawn.
    3.64 V a cell at 50% is on the low side but within range.
- **Response:** upower now warns at 8% and shuts down at 5%
  (`modules/nixos/power-management.nix`, 2026-11-08), so a clean
  shutdown comes before the pack's cut-off even if the gauge reads a few
  points high.
- **Discharge test 2 (2026-11-08 15:03 → 19:39): passed.**
  `~/Projects/datum/battery-2026-11-08-1502.log`, 1647 samples, no read
  errors, the percentage fell one point at a time from 100 to 5. On
  the HP brick until unplugged at full. It ran 4 h 36 min at about 16 W
  on average (a `nh os switch` build ran part of the way), delivered
  73 Wh again (the same as test 1), and averaged 11.31 V.

  | Charge | Test 1 | Test 2 | Test 2 load |
  |---|---|---|---|
  | 90% | 12.37 V | 12.24 V | 2.5 A |
  | 50% | 10.93 V | 10.72 V | 3.2 A |
  | 30% | 10.62 V | 10.61 V | 1.2 A |
  | 10% | 9.75 V | 10.09 V | 1.8 A |
  | 6% | 9.36 V | 9.67 V | 1.4 A |
  | 5% | | 9.50 V | 1.4 A |

  - **Clean shutdown at 5%:** capacity first read 5 at 19:39:03, and at
    19:39:38 logind logged `poweroff requested from client ... ('upowerd')`.
    The journal runs through to `Journal stopped` at 19:39:44; no hard
    cut. The lowest voltage seen was 9.34 V, in a brief load spike at 5%,
    well above test 1's 8.96 V at the cut.
  - **Why 35 s after 5% first showed:** upower polls the battery about
    every 30 s. It uses the kernel's integer `capacity`, not
    charge_now/charge_full: after the reboot it showed `percentage: 5%`
    while its energy figures gave 4.07/80.94 Wh = 5.02%. So the action
    fires when the gauge first reports 5, not when the charge reaches
    5.00%.
  - The bottom of the curve sat 0.3 V higher than in test 1 at the same
    percentage: the gauge, now calibrated (full 7008 mAh after this
    cycle), no longer reads high near empty.
- **Verdict (2026-11-08): pack accepted.** It charges on the brick and on
  both USB-C ports, gives about 73 Wh on each of two cycles, never
  garbles a reading, and with the 5% action shuts down cleanly. Test 1's
  hard cut was a first-cycle gauge reading high plus a 2% action. If a
  hard cut ever comes back above 5%, write to BTI/ProVantage with both
  logs (the return window runs to 2026-12-07).

#### Discharge test

Run the logger in a terminal, then unplug the charger. A copy that runs
as-is (the block below doesn't copy cleanly out of rendered Markdown) is
`~/Projects/datum/battery-logger.sh`. It logs to
`~/Projects/datum/battery-<date>-<time>.log` and echoes each line. It writes one line
every 10 s: time, status, percentage, then voltage, current and charge in
the kernel's raw units (µV, µA, µAh; 12936000 is 12.94 V). Each value is
synced to disk as soon as it's read, so the log survives a power cut. The
journal doesn't; it lost the last ~3 minutes before the 10-17 cut.

It is built to keep going when the battery's readings go bad. On 10-18
the first version stopped by itself, two minutes before the shutdown,
probably on a read that never returned. Now:
- each read has a time limit, and a failed or hung read logs `ERR:<field>`
  instead of stopping the loop
- if a read hangs anyway, the unfinished last line shows which field it was
- values are logged as they come, with no arithmetic, so a garbled value
  can't break it

```sh
log=~/battery-$(date +%F-%H%M).log; b=/sys/class/power_supply/BAT0
while :; do
  printf '%s' "$(date +%T)" >> "$log"
  for f in status capacity voltage_now current_now charge_now; do
    printf ' %s' "$(timeout -k 1 3 cat "$b/$f" 2>/dev/null || echo "ERR:$f")" >> "$log"
    sync "$log"
  done
  printf '\n' >> "$log"; sync "$log"; sleep 10
done
```

`upower --monitor-detail` in a second terminal shows the same readings
live.

A healthy run looks like this: the percentage falls one point at a time,
the voltage sinks slowly toward 11.5–11.6 V, and the machine warns and
shuts down cleanly at low charge. Signs of trouble: percentage jumps, a
cut-out while the voltage is still well above 11.6 V, or a fast voltage
drop under load. To check behaviour under load, run something heavy
mid-test, such as a local `nix build` or `stress-ng`.

#### After an unexpected power-off

Collect this soon after rebooting. Plugging in starts overwriting the
recent history.

1. Confirm the old boot ended abruptly:
   `journalctl -b -1 -n 30 --no-pager` (no "Powering off" at the end) and
   `journalctl -b 0 | rg uncleanly`.
2. Read upower's history. The files in `/var/lib/upower` are root-only,
   but D-Bus serves the same data without root:

   ```sh
   for k in charge rate voltage; do
     echo "== $k"
     gdbus call --system --dest org.freedesktop.UPower \
       --object-path /org/freedesktop/UPower/devices/battery_BAT0 \
       --method org.freedesktop.UPower.Device.GetHistory "$k" 3600 200 |
     rg -o '[0-9]{10}, [0-9.]+, (uint32 )?[0-9]+' | sed 's/uint32 //' |
     while IFS=', ' read -r t v s; do
       printf '%s %8.2f state=%s\n' "$(date -d @$t '+%F %T')" "$v" "$s"
     done | sort
   done
   ```

   States: 1 = charging, 2 = discharging, 4 = full. A `0.00 state=0` row
   marks upower starting at boot, so the rows just before it are the last
   readings. 3600 is the look-back in seconds; raise it for longer runs.
3. Keep the logger's file, if one was running.
4. Add the incident above, with the time, the last voltage and percentage,
   and whether the readings jumped.

### Hard freeze while idle at the greeter (2026-12-02)
- **What:** booted 09:09, left at the greeter on the HP brick (`ADP1`
  on-line). Found frozen at 11:20, the clock showing 10:31. SysRq did
  nothing, so it was a power-button reset. Kernel 7.3.7.
- **Evidence:** Prometheus (management) scraped node_exporter every 15 s
  until **10:31:29**; 10:31:44 failed. Up to then the machine was idle
  and healthy: load 1.0 flat since boot, CPU ~1% busy, 0 blocked
  processes, 15 GB available, dirty pages 0, coretemp 40–44 °C, NVMe
  30 °C. The journal's last entry is 10:17:51 (firewall drops of
  Syncthing from .58); nothing at all was logged after that, which fits
  an idle greeter. No timer was due near 10:31. No warning, oops or
  lockup message before it. The greeter's one `Atomic commit failed:
  Device or resource busy` at 10:13:14 is routine (Umbriel logs dozens
  a day).
- **Not the same as 11-25/11-26:** those hung in suspend/reboot on the
  stuck nouveau device lock (see the MX150 entry); this one froze while
  running, with no suspend.
- **Why no trace:** TLP's `NMI_WATCHDOG` default (0) had switched the
  hard-lockup detector off, and a detected lockup only logged a warning
  that dies with the RAM. `/var/lib/systemd/pstore` wasn't preserved
  either. Since 12-02, `lockup-detection.nix` turns the detector on and
  panics on hard/soft lockups, so EFI pstore keeps a record, and
  impermanence.nix keeps `/var/lib/systemd/pstore`.
- **Suspects** (none supported by evidence yet): the MX150 root port in
  D3cold via ACPI power resources (new on 11-26, the only recent
  power-path change; first freeze in the six days since); i915/PSR or
  package C-states at idle; a 7.3.x regression.
- **Next freeze:** `sudo ls -l /var/lib/systemd/pstore/`. A record →
  read the backtrace. No record → below the kernel (firmware/PCIe/SoC);
  then the first test is dropping `RUNTIME_PM_ENABLE` in `dgpu-mx150.nix`.
- **2026-12-02, second freeze (deliberate test):** booted 13:33, left at
  the greeter (no login), on the brick. Last scrape **18:13:59**; the
  journal's last entry 18:07:35, nothing unusual. **pstore empty** with
  the lockup detector on, so no single-CPU lockup: either below the
  kernel or every CPU at once.
- **Kernel correlation:** both freezes are on 7.3.7 (first booted
  12-02 09:09). On 11-29 under 7.3.6, datum sat at the greeter 7 h 25 min
  and was fine. Between the last 7.3.6 generation (252) and the first
  7.3.7 one (254), `nix store diff-closures` shows only the kernel,
  flatpak, nsncd and a few Python libraries changed; greeter, Umbriel,
  Mesa and firmware did not. The 7.3.7 changelog includes
  `drm/i915/psr: Flush on cursor update also when not using Selective
  Fetch` and dm-crypt write-path changes; nothing proves either.
  Three data points, a correlation only.
- **Decision (Rik, 12-02):** no kernel pin. Rik logs in right after
  every boot, and kernels change about weekly, so a greeter-only freeze
  doesn't matter in practice. The greeter was left up only by accident
  (morning) and as a test (afternoon). Next test: overnight 12-02/03,
  logged in, idle, still 7.3.7. If it freezes logged in too, revisit the
  pin (an extra nixpkgs input at the 11-29 release, `e713fda`, used only
  for `boot.kernelPackages`, as `nixpkgs-mcp` is pinned).

## 2. Waiting on upstream: temporary, with a removal condition

### Gaze: RGB camera given as `/dev/video0` instead of `usb:`
- **Where:** `modules/nixos/facial-auth.nix`
- **What:** Gaze 0.3.9's `usb:` resolver filters to `video/x-raw`, and the
  camera's colour node offers only MJPEG, so the RGB source has to be the
  device node itself. If the numbering ever shifts, face auth fails over
  to the password; nothing breaks.
- **Remove when:** Gaze's resolver accepts MJPEG-only nodes. Then switch
  back to `builtinCamera`.
- **No upstream issue is referenced.** Worth filing one, or noting it if
  one exists.

## 3. Deferred or not yet done

### Gaze tuning
- **Where:** `modules/nixos/facial-auth.nix`
- `parallel_capture = "auto"`, line 91. Try it "once the serial setup has
  proven itself."
- `security.level = "high"`, line 97. Named as the next step up; the CPU
  should handle it.
- Anti-spoof threshold 0.8 → 0.95, line 104. Optional.
- **2026-12-21:** a stash from 2026-12-07 (Gaze v0.6.1 plus
  `parallel_capture = "auto"`, held back by GunduLabs/gaze#1153) is saved
  as `~/Projects/nix/datum/gaze-v0.6.1-stash-2026-12-07.patch`. #1153 was
  merged on 12-07 and v0.6.2 is out (12-12), so the bump is unblocked.

### MX150: nouveau blacklisted, card powered off
- **Where:** `modules/nixos/dgpu-mx150.nix`.
- **What:** since 2026-11-24 nouveau's probe oopsed on every boot
  (`gp102_acr_wpr_patch`) and the stuck device lock hung reboot and
  suspend; it had already reported `fb: 0 MiB` since 11-20 (2048 MiB on
  11-19). Since 2026-11-26 nouveau is blacklisted and TLP's
  `RUNTIME_PM_ENABLE` sets `power/control = auto` on the GPU and its
  root port (00:1c.0), which puts both in **D3cold** (checked on AC
  2026-11-26; with nouveau it only ever reached D3hot). This also closes
  the old "power state on battery" item from the 2026-10-16 laptop-swap
  follow-ups.
- **Next:** optional, a discharge-rate reading on battery (upower) for
  the record. Open question: nouveau regression in 7.3.5 or a failing
  card. To test, drop the blacklist and check `journalctl -k -b` for the
  fb size and an oops; expect a hard power-off if it still crashes.

## 4. Workarounds for upstream behaviour (no removal condition)

| Workaround | Where | Recheck when |
|---|---|---|
| `restartTriggers` on gazed, which the upstream module lacks. Depends on `mutableConfig = false` | `modules/nixos/facial-auth.nix` | upstream adds triggers, or `mutableConfig` is flipped |

## 5. Known limitations and gotchas

- **Face templates are sealed to this TPM** (`storage.encrypt_templates`,
  on since 2026-10-17). BIOS, kernel and Secure Boot updates don't affect
  them, because the seal has no PCR policy. But clearing the TPM or moving
  `/var/lib/gaze` to other hardware makes them unreadable, and gazed
  refuses to start: re-enroll with `gaze add-face`. The same refusal
  happens if plaintext templates ever reappear (from an old backup, say),
  and the fix is the migration in `modules/nixos/facial-auth.nix`.
- **Face unlock on Noctalia's lock screen goes through PAM `login`**
  (hardcoded in noctalia). Since 2026-10-17 Gaze sits in `login` and not
  in `greetd`, which reaches it through `substack login`. On the lock
  screen: press Enter on the empty field, then look
  (`lockscreen.allow_empty_password` in `assets/rik/noctalia.toml`). A typed
  password also goes through Gaze first, so unlocking away from the camera
  waits for it to give up. Console (tty) logins accept a face too.
  `modules/nixos/facial-auth.nix`, the PAM comment block.
- **`gaze doctor` reports `pam_gaze.so` missing**, a false positive on
  NixOS. `CLAUDE.md`
