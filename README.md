# Field Log

An offline-first Flutter visit log for field agents. Enter a shop, pick an outcome and optionally leave a note. The dashboard opens on today. Choose a date from the past seven days to see that day's outcomes and sync progress. The sync status covers all pending visits, even those outside the selected date. Log visit always returns to today.

<p>
  <img src="screenshots/visits.png" width="280" alt="Today's shop visits and sync indicators">
  <img src="screenshots/form.png" width="280" alt="Log a visit with the Follow up outcome selected">
</p>

*Phone layouts with sample data.*

## Run

With Flutter 3.44 and Chrome installed, run this from the project root:

    flutter run -d chrome --web-port=7357

For Android or iOS, start an emulator or simulator and run `flutter run` with that device selected. iOS builds need macOS and Xcode. Initial dependency downloads require internet access. No credentials, API keys or backend are needed.

## Try an outage

1. Open the sliders menu at the top right and select **Simulate server outage**.
2. Log a visit. It stays **Pending sync** after the mock request fails. Try **Retry** while the outage is active.
3. Tap **Restore simulated server** and watch the visit change to **Synced**.
4. On a phone, enable airplane mode, log another visit and restart while offline. The record is still there. Reconnect to drain the queue. The simulated outage switch resets on restart.

Use the same device, browser profile and port to keep local data. Clearing app or site storage erases the demo. The web version needs to load before testing offline behavior.

## How it works

- `lib/main.dart` contains the two screens, network listener, resume check and local-day refresh.
- `lib/log.dart` uses a GetX controller and a Sembast database. An Obx widget observes the visit list and sync indicators. The form keeps unsaved input local. Mobile writes to the documents directory and web uses IndexedDB. A single record stores both visit data and pending status, so a crash cannot separate the save from the queue.
- The sync worker handles one batch at a time. Failed requests retry in the foreground after 2, 4, 8 seconds and so on, up to 60 seconds. A new save during upload schedules another pass. Connection changes and manual retries also trigger sync.
- The mock server writes to a separate collection using the visit ID as its key. A lost acknowledgement can cause another upload without creating a duplicate. **Synced** means the local stub acknowledged the visit. No shop information leaves the device.

## Check the work

    flutter analyze
    flutter test

Six tests cover reopening a real database, date rollover, lost acknowledgements, automatic retries, concurrent saves, form validation and the GetX transition from pending to synced, and returning to today after reviewing a previous day.

## Next change

I would replace the stub with an authenticated API that accepts a device-independent UUID as an idempotency key. The current integer ID is unique only within one local database. Background sync while the app is closed, attachments and a full historical view are outside this demo.

## Codex

Codex generated the implementation, test cases and these setup notes from the assignment brief. GetX replaced the initial Cubit implementation. The simulated outage lets reviewers reproduce failures without external infrastructure.
