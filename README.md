# Kyle's Umbrel App Store

Community app store for umbrelOS.

| App | What it does |
| --- | --- |
| **MS Mail** (`kyle-ms-mail`) | Recommended. Windows 11 Enterprise LTSC VM with the new Outlook, plus Apache Guacamole, so Outlook opens in any browser with clipboard and audio. |
| **Outlook Box** (`kyle-outlook-box`) | Just the Windows VM with the new Outlook, viewed with the basic built-in web viewer or RDP on port 3389. |
| **openGym** (`kyle-opengym`) | Self-hosted gym tracker ([openGym](https://github.com/DuarteSantos8/openGym) 1.4.5, AGPL-3.0). Port 18090. See [openGym](#opengym) below. |
| **Kcalendar** (`kyle-kcalendar`) | Family calendar, lists and chores for phones, computers and a wall display. Port 18070. See [Kcalendar](#kcalendar) below. |
| **OpenFamily** (`kyle-openfamily`) | Self-hosted family location sharing, a Life360 alternative ([OpenFamily](https://github.com/wheresfrank/openfamily), AGPL-3.0). Port 18100. The phone app needs HTTPS. See [OpenFamily](#openfamily) below. |

Install MS Mail or Outlook Box, not both: each one runs its own Windows VM.

## Add to Umbrel

In umbrelOS: **App Store → ⋯ (top right) → Community App Stores**, paste
`https://github.com/kyleken/umbrel-apps`, click **Add**, then **Open**.

## Reach it over Tailscale

Install the official **Tailscale** app from the Umbrel App Store and sign in.
Then from any device on your tailnet open:

- MS Mail: `http://<umbrel-tailscale-name>:18080`
- Outlook Box: `http://<umbrel-tailscale-name>:18006`, or RDP to `<umbrel-tailscale-name>:3389`
- openGym: `http://umbrel:18090` (or another Tailscale form), after setting `ORIGIN` (below)
- Kcalendar: `http://umbrel:18070`, and `http://umbrel:18070/display` for a wall display
- OpenFamily: `http://umbrel:18100/admin` for the admin panel in a browser. The phone app needs an HTTPS address (see [OpenFamily](#openfamily))

## Notes (MS Mail and Outlook Box)

- Needs an x86 Umbrel with VT-x / AMD-V enabled. About 4-4.5 GB RAM and up to 64 GB disk.
- First boot downloads and installs Windows unattended (20-40 min).
- `windows-setup/setup.ps1` runs once at the end of the Windows install. It
  installs the new Outlook, allows RemoteApp, and turns off automatic sign-in. Its log
  is at `C:\OEM\setup-log.txt`. To re-run it by hand, open PowerShell as
  Administrator in Windows and run:
  `iwr -UseBasicParsing https://raw.githubusercontent.com/kyleken/umbrel-apps/main/windows-setup/setup.ps1 | iex`
- Both apps install the full Windows 11 Enterprise LTSC 2024 image (the
  `11l` evaluation image expires and shuts down every hour). Activate it with
  your own key inside Windows: Settings → System → Activation → Change
  product key. Never put your key in this public repo.
- If your key is for **IoT** Enterprise LTSC, change `VERSION` to
  `win11x64-enterprise-iot` in the app's `docker-compose.yml` before installing.
- This repo must stay **public**: the Windows VM downloads `setup.ps1` from it.

## openGym

openGym runs here over plain http, and you sign in with your profile name and a password.
Use it over Tailscale, which encrypts the traffic between your devices. Nothing is opened to
the internet.

What the package sets up:

- Images pinned to openGym `1.4.5`; data in `data/opengym` of the app's folder.
- The first profile becomes the admin and owner. It needs a **setup code**: the password
  umbrelOS shows on the app's page. Once that profile exists the code is gone, and new
  profiles need an invite code from the admin dashboard (`INVITE_ONLY=1`).
- Password sign-in on (`PASSWORD_LOGIN=1`), guest mode off (`ALLOW_GUEST=0`), AI Coach off.
- The icon is openGym's own logo (`frontend/public/icon-512.png` from openGym v1.4.5, © Duarte
  Santos, AGPL-3.0). This package is not made or endorsed by the openGym project.
- Umbrel's own login is off for this app. It would block the phone app, and openGym has its
  own sign-in.

Over plain http you don't get passkeys, offline use, push notifications, or the iPhone app
(the Android app can connect over http). Those need HTTPS, which can be added later without
losing data.

### 1. Pick one address and set ORIGIN

openGym accepts sign-ins from exactly one http address, the one in `ORIGIN`. Use the
address you type to reach your Umbrel over Tailscale, so the same one works on the laptop
and the phone, at home and away. Any of these works; pick one and use only that:

- the MagicDNS short name: `ORIGIN=http://umbrel:18090`, `RP_ID=umbrel`
- the full MagicDNS name: `ORIGIN=http://umbrel.tail1234.ts.net:18090`,
  `RP_ID=umbrel.tail1234.ts.net`
- the Tailscale IP, if MagicDNS is off: `ORIGIN=http://100.x.y.z:18090`, `RP_ID=100.x.y.z`

No trailing slash. Any other address, including `http://umbrel.local:18090` and the Umbrel
dashboard tile, opens the page but refuses to sign in ("This server only takes changes made
at …"). To check what's set:
`sudo docker logs kyle-opengym_api_1 2>&1 | grep "gym-api on" | tail -1`.

**umbrelOS 2.x** (tested on 2.0): right-click the openGym icon on the home screen, open
its settings, and set `ORIGIN` and `RP_ID` under the environment variables. Save, then
right-click the icon again and choose **Restart**. The defaults are `http://umbrel.local:18090`
and `umbrel.local`.

**umbrelOS 1.x**, which has no app settings, or as a fallback on 2.x: open **Settings →
Advanced settings → Terminal → umbrelOS** (or SSH in) and put the two lines in a file, then
restart the app. This file, if present, wins over everything else:

```sh
sudo tee ~/umbrel/app-data/kyle-opengym/data/settings/opengym.env >/dev/null <<'EOF'
ORIGIN=http://umbrel:18090
RP_ID=umbrel
EOF
```

Either way, confirm with the log command above: it should end with
`(rpID=umbrel, origin=http://umbrel:18090)` (or your choice).

### 2. Create your admin profile

1. Copy the password from openGym's page in umbrelOS.
2. Open your `ORIGIN` address, choose **Create new profile**, pick a name and a long
   password (10+ characters; a passphrase is best), and paste the copied password as the
   invite code. The field keeps the first 40 characters; that's expected.
3. Check **Settings → Account → Admin dashboard** is there.

### 3. Phone and laptop

Install Tailscale on each device and connect it to the same tailnet. Open the `ORIGIN`
address and sign in with your profile name and password. On a phone you can add it to the
home screen as a shortcut. Tailscale has to be connected to use openGym, at home too.

On Android you can also use the openGym app: choose **Connect to my server**, type the
`ORIGIN` address including `http://`, and enter the code from **Settings → Account → Pair
the mobile app** in a signed-in browser. The app then works offline and syncs when Tailscale
reconnects.

### 4. Back up

Everything is in `~/umbrel/app-data/kyle-opengym/data/opengym` (accounts, workouts,
uploads, and `secret`, which signs sessions). Umbrel's own backups include it. For a manual
copy, stop the app in umbrelOS, then:

```sh
sudo tar czf ~/opengym-$(date +%F).tar.gz -C ~/umbrel/app-data/kyle-opengym/data opengym
```

Restore by stopping the app, extracting that archive into the same folder, and starting it.
Each person can also export their own data in **Settings → Data & backup**. The archive holds
password hashes and the activity log, so keep it private.

### Forgot the password?

Admins can't reset their own password from the dashboard. Keep it in a password manager.
If it's lost anyway, see "Recovery codes" in openGym's `docs/SELF_HOSTING.md`.

### Updating

Change both image tags in `kyle-opengym/docker-compose.yml` and `version` in
`umbrel-app.yml`, push, then remove and re-add the store in umbrelOS and click **Update**.

## Kcalendar

Kcalendar runs here over plain http, and each family member signs in with their own Kcalendar
account. Use it over Tailscale away from home. Nothing is opened to the internet.

What the package sets up:

- Image pinned to Kcalendar `0.1.0` (built from a private repository), with PostgreSQL 17;
  data in `data/app` (backups in `data/app/backups`) and `data/db` of the app's folder.
- Umbrel's login is off (`PROXY_AUTH_ADD=false`), because the wall display must never see a
  login page. Kcalendar checks every request itself.
- The first admin needs a **setup code**: the password umbrelOS shows on the app's page. After
  that, add family members and send invite links from Kcalendar's Family page.
- A wall display: open `http://umbrel:18070/display` on the screen, then enter the code it shows
  in Kcalendar under Settings > Wall displays.

0.1.0 is the foundation: family members, sign-in, wall display pairing, settings, live updates
and nightly backups. Calendar, lists and chores come in later versions.

## OpenFamily

OpenFamily is a self-hosted family location tracker: a live map, SOS, Help and Check In
alerts, saved places, and 90 days of history. Family members use its Android app; you manage
everything from the web admin panel at `/admin`.

What the package sets up:

- OpenFamily at upstream commit `6b6968c` (2026-10-22). OpenFamily publishes no Docker images,
  so `.github/workflows/openfamily-image.yml` builds the API from that commit for amd64 and
  arm64 and pushes it to `ghcr.io/kyleken/openfamily-api`. The database is
  `timescale/timescaledb-ha:pg16` (PostgreSQL with PostGIS and TimescaleDB), as upstream uses.
  Both are pinned by digest.
- Data: the database is in `data/db` of the app's folder (back it up); the cached Android APK
  is in `data/apk`.
- The first platform admin is created on first start: `admin@openfamily.local`, with the
  password umbrelOS shows on the app's page. Change it in the admin panel's Settings. Leave the
  email as it is: the server re-creates that account if it's missing.
- Open signup is closed. Family members join with an invite code from the admin panel or from
  a family admin in the app.
- Umbrel's login is off (`PROXY_AUTH_ADD=false`), because the phone app talks to the API
  directly. OpenFamily checks every request itself.
- Left out from upstream: Caddy (Umbrel serves the app instead), ntfy (Android push while the
  app is closed) and the self-update sidecar (it needs the Docker socket; update from this
  store instead). In-app alerts and the live map work without ntfy while the app is running.
- The icon is OpenFamily's own logo (`assets/brand/openfamily/openfamily-icon-on-accent.svg`,
  AGPL-3.0) on its accent colour. This package is not made or endorsed by the OpenFamily project.

### HTTPS is required for the phone app

The Android app refuses plain http (`usesCleartextTraffic="false"`) and only trusts public
certificates, so `http://umbrel:18100` works for the admin panel in a browser but not for
phones. Give the app an HTTPS address with a real certificate, for example:

1. **Tailscale Serve:** run `tailscale serve --bg 18100` inside the Umbrel Tailscale app's
   container (for example `sudo docker exec -it $(sudo docker ps -qf name=tailscale) tailscale serve --bg 18100`),
   then use `https://umbrel.<tailnet>.ts.net`. Every
   family member's phone needs Tailscale switched on, all the time, so locations keep arriving.
2. **Your own domain** with a Let's Encrypt DNS-01 certificate in Nginx Proxy Manager, pointed at
   the Umbrel's Tailscale IP. Same Tailscale requirement as option 1.
3. **Public access** (Cloudflare Tunnel or a port forward): phones don't need Tailscale, but the
   server is on the internet. Read upstream's `docs/self-hosting.md` first.

### First steps

1. Install OpenFamily from this store and open it. Umbrel opens `/admin`.
2. Sign in with `admin@openfamily.local` and the password on the app's page in umbrelOS.
3. Settings: change the password. Families: rename your family and create invite codes.
4. APK: download the Android app and install it on each phone. Enter your HTTPS address, then
   sign in (you) or register with an invite code (everyone else).
5. On each phone allow location **Always**, notifications, and the battery exemption.

### Backups

Stop the app, then copy `~/umbrel/app-data/kyle-openfamily/data/db`. Or, while it runs:
`sudo docker exec kyle-openfamily_db_1 pg_dump -U openfamily openfamily > openfamily.sql`.

### Updating OpenFamily

Change `OPENFAMILY_REF` and `IMAGE_TAG` in the workflow and push. The run's summary lists the
new digests; put them in `kyle-openfamily/docker-compose.yml` and bump `version` in
`umbrel-app.yml`.
