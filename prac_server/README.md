# Local Practice Server (`json-server`)

Local REST API for the offline-first `Beneficiary` practice module in `lib/prac`.

## 1. Start the server

Run from the project root (`/home/niaz/StudioProjects/bus_koi`):

```bash
npx --yes json-server@0.17.4 prac_server/db.json --port 3000
```

> **Why `0.17.4`?**  
> `json-server@0.17.4` supports `?_page=<n>&_limit=<n>` returning a JSON array directly and auto-increments numeric `id`s on `POST` (unlike v1.x).

Verify the server is running:

```bash
curl -s "http://localhost:3000/users?_page=1&_limit=5"
```

## 2. Connect Android Emulators / Devices (`adb reverse`)

`BeneficiaryRepository` in `lib/prac/repo/beneficiary_repository.dart` points to:

```text
http://localhost:3000/users
```

Because `localhost` inside an Android emulator/device refers to the device itself (and `10.0.2.2` may not work on all emulator setups), forward device port `3000` to your host machine's port `3000`:

1. List connected devices/emulators:
   ```bash
   adb devices
   ```
2. Forward port `3000`:
   - If only **one** device/emulator is connected:
     ```bash
     adb reverse tcp:3000 tcp:3000
     ```
   - If **multiple** emulators/devices are connected (run once per device):
     ```bash
     adb -s <device-id> reverse tcp:3000 tcp:3000
     ```
3. Confirm active port forwards:
   ```bash
   adb -s <device-id> reverse --list
   ```

> **Note:** `adb reverse` is per-device and per-session. If you launch a new emulator or restart an existing one, run `adb reverse` again for that device (otherwise the app will show `connection refused`).

## 3. Data File (`prac_server/db.json`)

- Persists `POST`, `PUT`, `PATCH`, and `DELETE` changes directly to `prac_server/db.json`.
- Each record in `users` contains:
  - `id` (int)
  - `name` (string)
  - `email` (string)
  - `phone` (string)
  - `address` (string)
  - `version` (int)
  - `updatedAt` (UTC ISO-8601 string, used by the LWW twin sync)
