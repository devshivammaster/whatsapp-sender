# How to Install WhatsApp Sender Helper on iPhone 16 Pro Max

## Method 1: Install Directly Using a Mac + Xcode (Recommended & Free)

1. **Copy the `ios-app` folder** to a Mac (via AirDrop, USB drive, iCloud, or Git).
2. **Open the project in Xcode**:
   - Double-click `ios-app/WhatsAppSenderHelper.xcodeproj`.
3. **Connect your iPhone 16 Pro Max**:
   - Plug your iPhone 16 Pro Max into the Mac using a USB-C cable.
   - Unlock the iPhone and tap **Trust This Computer** if prompted.
4. **Enable Developer Mode on iPhone 16 Pro Max** (one-time step):
   - On your iPhone, go to **Settings > Privacy & Security > Developer Mode** and turn it **ON**, then restart your iPhone if asked.
5. **Sign the App in Xcode**:
   - In Xcode, click the **WhatsAppSenderHelper** project at the top of the left sidebar.
   - Select the **WhatsAppSenderHelper** target > **Signing & Capabilities**.
   - Check **Automatically manage signing**.
   - Under **Team**, select your Apple ID (free personal Apple ID works; you may need to add it in **Xcode > Settings > Accounts**).
   - Change **Bundle Identifier** to something unique, e.g. `com.yourname.WhatsAppSenderHelper`.
6. **Build & Run**:
   - At the top of Xcode, select your **iPhone 16 Pro Max** as the run destination.
   - Click the **Play (▶)** button (or press `Cmd + R`).
7. **Trust the Developer Certificate on iPhone**:
   - The first time you open the app, iOS may say *"Untrusted Developer"*.
   - Go to **Settings > General > VPN & Device Management** > tap your Apple ID > tap **Trust**.
   - Open **WA Sender** from your Home Screen!

> **Note on Free Apple ID:** Apps installed with a free Apple ID expire after 7 days and can be refreshed by re-running from Xcode. With a paid Apple Developer account (\$99/year), they last 1 year (or can be distributed via TestFlight).

---

## Method 2: From Windows (No Mac Available) — Cloud Build + Sideloadly / AltStore

Because Apple requires macOS/Xcode to compile Swift/iOS binaries, you cannot compile `.ipa` files directly on Windows. If you only have a Windows PC:

1. **Build the `.ipa` in the cloud** (for example, push `ios-app/` to a private GitHub repository and use a free `macos-latest` GitHub Actions runner with `xcodebuild` to produce an unsigned `.ipa`).
2. **Install Sideloadly** (https://sideloadly.io) or **AltServer/AltStore** on your Windows PC (with iTunes/Apple Devices installed).
3. **Connect your iPhone 16 Pro Max** via USB-C to Windows.
4. Drag the `.ipa` into **Sideloadly**, enter your Apple ID, and click **Start** to sign and install it onto your iPhone 16 Pro Max.
5. Enable **Developer Mode** and **Trust** the certificate in **Settings > General > VPN & Device Management**.

