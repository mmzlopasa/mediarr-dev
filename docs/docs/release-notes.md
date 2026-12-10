---
title: What's new
---

# What's new

The server and the web come as one version, such as `v0.2.40`. The apps have versions of their own, such as `app-v0.10.0`. To update the server, see [upgrading](/install/upgrading). The apps are at [cdn.mediarr.app/apps/mediarr.apk](https://cdn.mediarr.app/apps/mediarr.apk) and [mediarr.ipa](https://cdn.mediarr.app/apps/mediarr.ipa).

## Apps

### app-v0.10.16
- While a video is zoomed in, its play button stays out of the way; it comes back once the video is zoomed out.

### app-v0.10.15
- The bars and the panel over a photo or video open with a long press, not a tap, so a stray tap never covers the photo. A tap on a video plays or pauses it.
- A video zooms like a photo: with two fingers, or a double tap where it should go in.

### app-v0.10.14
- On a video and on a 360° photo, a tap also shows or hides the bars. A video plays and pauses with the large button in the middle, shown with the bars or while it is paused.

### app-v0.10.13
- A photo or video opens full screen, as in a gallery, ready to zoom and swipe. One tap brings the bars and the panel with Share, Favourite, Save, Edit and Delete; the next tap hides them.

### app-v0.10.12
- Android: the soft colours behind the screens are now a picture instead of being drawn live; on some graphics, the app could not start.

### app-v0.10.10
- In the account, the server's backups are now called Server backup, so they are not mistaken for this phone's Backup.

### app-v0.10.9
- A new look for the app: dark by default, colours taken from the photo you are looking at, large rounded photo cards, a floating tab bar with its own upload button, and serif titles. Light stays a choice under Appearance.
- The photo view shows the photo on a soft backdrop, a strip of nearby photos, and Share, Favourite, Save, Edit and Delete one tap away.
- Android: the back gesture now previews where it goes.

### app-v0.10.8
- Upload shows Recents first, newest at the top, and a folder of the phone can be chosen instead.

### app-v0.10.7
- A larger app icon: the fan fills the tile instead of sitting small on black.

### app-v0.10.6
- [App lock](/features/mobile-app#app-lock): the app opens only with your fingerprint, face or the phone's own PIN, at every start and after a time you choose away from it. The list of recent apps shows only the logo. Backup and the widget keep working while it is locked.

### app-v0.10.4
- Android: a large photo or video whose upload was cut off goes on from where it stopped, instead of starting again.

### app-v0.10.3
- A button saves photos to the phone, in the viewer and when choosing several.
- Free up space asks the server again right before it removes anything, and on Android checks the photo on the phone again, so nothing that changed or is missing on the server is removed.
- Live Photos uploaded by hand send their video too, and on an iPhone a RAW+JPEG photo backs up its RAW as well.
- Android: backup notices a photo edited after it was sent, other apps cannot pass the app its own private files, and the widget handles large pictures.
- Chromecast, DLNA and finding the server on Wi-Fi are hardened against devices that answer badly, and many places where the app could stop or spin are fixed.
- Mediarr Dev has the same icon as Mediarr.

### app-v0.10.2
- Backup keeps "only new photos" when albums change, waits instead of giving up when the server cannot be reached, retries failed files by itself, and waits for Wi-Fi for photos the iPhone keeps only online.
- On Android, backup asks for access to photo locations and never sends a copy without them. Keys are kept encrypted.
- The home screen widget shows its photo also on a tinted home screen, in your language, and is cleared when you sign out.
- A sign-in link from outside the app asks before signing in to a server.

### app-v0.10.1
- One tap on a photo hides the bars and the status bar, so the whole photo shows.
- On an iPhone, the widget screen checks the installation and says why the widget is not offered, when it is not.

### app-v0.10.0
Everything from the server versions up to v0.2.40: culling, smart memories, export, Play on TV, and the refined screens.

### app-v0.9.0
Everything up to v0.2.35: duplicates and Clean up, dates and places of many photos, signing in with a QR code, administration in the app, four languages, and private links.

## Server and web

### v0.2.45
- The check for a new version asks `cdn.mediarr.app` instead of GitHub, and sends a random number for the installation, its version and how many accounts it has, so the number of installations can be counted. Nothing else is sent; `UPDATE_CHECK=off` stops the check and the count.
- `TZ` in `.env` sets the time zone for the hour of scheduled backups; without it, the hour is in UTC.
- The timeline and the other month lists are grouped up to twice as fast.
- Pictures made while you wait (for sharing, the TV and profile photos) go through the same time limit and safe file names as the background work.

### v0.2.44
- The descriptions a local model writes are called automatic descriptions. **If `COMPOSE_PROFILES` in `.env` lists `ai`, change it to `descriptions`.**
- The server sends security headers with every answer, and a policy that lets the web app load only its own code.
- The phone's album sync and backup report are accepted again for large libraries; they were refused as too big.
- Passwords asked again when signed in, and many inputs, are limited; creating an album can no longer leave half an album behind.
- Faster on large libraries: lists of photos up to four times faster, the web app loads half as much, and a nightly clean-up that stopped after a minute now finishes.
- The database has its own network that only Mediarr reaches, logs are rotated, and memory limits can be set in `.env`. Download `docker-compose.yml` again when you upgrade.
- The service for smart search serves one request per model at a time where that matters, and starts with less in its image.
- New [Security](/administration/security) page, and corrections across the docs.

### v0.2.43
- [A dashboard for your services](/administration/monitoring#a-dashboard-for-your-services) can read the numbers of the whole server from `/api/stats`, with a key that can only read: photos, videos, the space they take, the newest upload and failed background work.

### v0.2.42
- Private links: details such as the camera and the date are left out of what the visitor sees too, an edited photo is shared as edited, and a download limit also covers playing a video.
- Moving files with the storage template can never write over another original.
- Keys from the API need the admin permission for everything an administrator can do.
- The page for an error says what happened and offers to try again; the public link page too.
- Escape closes only the topmost window, and the photo viewer keeps the keyboard inside it.
- The trash shows the server's number of days instead of a fixed one.
- Copies for the TV are removed with their photo, an import no longer hangs on a server that stops answering, and the log no longer lists requests a browser left as errors.
- The service for smart search checks every model it downloads, and gets only its own settings.

### v0.2.41
- One tap on an open photo hides the bars and the arrows, so the whole photo shows; the next tap brings them back.
- docs.mediarr.app shows the new icon.

### v0.2.40
- The screens added lately were checked on phones and computers, light and dark, in all four languages, and refined.
- Fixed: the duplicates page asked the server without end; the selection bar and the TV menu went off a phone's screen; German and Slovenian showed English dates and counts.
- Opening search starts loading the model that reads words, so the first query after a quiet while does not wait for it.

### v0.2.39
- [Play on TV](/features/tv): Chromecast, AirPlay and DLNA, from the viewer and the slideshow.
- An optional DLNA server, so a TV can browse your albums by itself.

### v0.2.38
- [Export](/features/export) of a whole library: originals, sidecars, albums and all the details in one JSON.

### v0.2.37
- [Smart memories](/features/memories): trips, a person through the years, birthdays, the year in photos and a month ago. A memory can be hidden, and a person left out.

### v0.2.36
- [Culling a shoot](/features/library#culling-a-shoot): pick, reject, stars and side-by-side comparison.
- [Smart search](/features/smart-search) lets its models go after a quiet while, and can run on another computer with a token.
- Search on 100,000 photos answers in about 0.2 s instead of 0.7 s.

### v0.2.35
- [Private links](/features/sharing#privacy-of-a-public-link): faces blurred, camera details and the date taken out, the visitor's name asked, and a list of who opened a link.
- Sending a photo from the app without its location, camera details or faces.

### v0.2.34
- [Languages](/features/languages): English, Croatian, German and Slovenian on the web, in the app and in e-mails.

### v0.2.33
- Administration in the app, the server's name, the QR code opening the app from the phone's camera, and duplicate videos.

### v0.2.30 to v0.2.32
- [Signing in with a QR code](/features/mobile-app#sign-in-on-a-phone-with-a-qr-code), and finding the server on the home Wi-Fi.
- [Duplicates and Clean up](/features/clean-up).

### v0.2.29
- [Dates, time zones and places](/features/editing) of many photos at once, also from a GPX track.
