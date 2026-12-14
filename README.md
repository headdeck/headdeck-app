# HeadDeck App

**A cross-platform, open-source administration application for Headscale, built with Flutter.**

HeadDeck provides a clean, responsive interface for managing your self-hosted [Headscale](https://github.com/juanfont/headscale) server from a single application. Connect directly to your server using a Headscale API key — no additional HeadDeck backend or hosted account is required.

> HeadDeck is an administration application, not a Tailscale VPN client. It does not establish a VPN connection or replace the Tailscale client.

## Features

- **Dashboard** — View users, devices, connectivity status and recently registered nodes.
- **Users** — Create, rename and delete users, and inspect their registered devices.
- **Nodes** — Inspect devices, IP addresses, tags, routes and connection status; rename, expire or delete nodes.
- **Device registration** — Guided registration using interactive authentication or pre-authentication keys, with platform-specific instructions.
- **Routes** — Review advertised subnet routes and exit nodes, and manage route approvals.
- **Pre-authentication keys** — Create, inspect, expire and delete registration keys, including reusable, ephemeral and tagged keys.
- **API keys** — Create, inspect, expire and delete API keys, with safeguards against modifying the current session key.
- **Policy editor** — Edit JSON/HuJSON access control policies with syntax highlighting, line numbers, undo/redo and manual formatting.
- **Settings** — Light, dark and system themes, optional device authentication and server connection information.

## Screenshots

### Dashboard

![HeadDeck dashboard in dark mode](docs/screenshots/dashboard-dark.png)

### Network management

| Users | Nodes |
| --- | --- |
| ![User management](docs/screenshots/users-dark.png) | ![Node management](docs/screenshots/nodes-dark.png) |
| **Routes** | **Pre-authentication keys** |
| ![Route management](docs/screenshots/routes-dark.png) | ![Pre-authentication key management](docs/screenshots/pre-auth-keys-dark.png) |
| **API keys** | **Policy editor** |
| ![API key management](docs/screenshots/api-keys-dark.png) | ![Policy editor](docs/screenshots/policy-dark.png) |

### Settings

![HeadDeck settings](docs/screenshots/settings-dark.png)

## Platforms

HeadDeck is built with Flutter for mobile and desktop, with responsive layouts for different screen sizes.

| Platform | Build target |
| --- | --- |
| Android | `flutter build apk` |
| iOS | `flutter build ios` |
| Windows | `flutter build windows` |
| macOS | `flutter build macos` |
| Linux | `flutter build linux` |
| Web | `flutter build web` |

Platform builds require the corresponding Flutter toolchain and platform-specific prerequisites. This table describes intended build targets, not a guarantee of tested releases on every platform. Device authentication depends on operating system support and is unavailable in the web build. Browser-based connections also require compatible CORS and HTTPS configuration on the server.

## Getting started

### Requirements

- A running Headscale server accessible from your device.
- A valid Headscale API key.
- A compatible Headscale API exposing the endpoints used by the application.
- [Flutter SDK](https://docs.flutter.dev/get-started/install) and the toolchain for your target platform when building from source.

### Generate an API key

On your Headscale server, run:

```sh
headscale apikeys create
```

Keep the generated key private. Consult the [Headscale documentation](https://headscale.net/) for API key management and version-specific CLI options.

### Connect to Headscale

1. Open HeadDeck.
2. Enter your Headscale server URL, for example `https://headscale.example.com`.
3. Enter your Headscale API key.
4. Select **Connect**.

The application uses `/api/v1` as its default API prefix. Enter the server URL without appending that prefix.

## Development

From the repository root:

```sh
flutter pub get
flutter analyze
flutter run
```

To run on a specific target, for example Windows:

```sh
flutter run -d windows
```

Use `flutter doctor` to check your development environment and `flutter devices` to list available targets.

### Project structure

```text
lib/
├── models/       # Headscale data models
├── providers/    # Authentication, network data and theme state
├── router/       # Application routing
├── screens/      # Authentication and management screens
├── services/     # Headscale API and device authentication
├── theme/        # Application themes
├── utils/        # Shared utilities
├── widgets/      # Reusable application widgets
├── app.dart
└── main.dart
```

### Technology

- Flutter and Dart
- Riverpod for state management
- Dio for HTTP requests
- GoRouter for navigation
- Flutter Secure Storage for saved session credentials
- Shared Preferences for application preferences
- Local Auth for supported device authentication
- Re-Editor and Re-Highlight for policy editing

## Security and privacy

HeadDeck communicates directly with your configured Headscale server. API keys are administrative credentials and should be protected accordingly.

- Use HTTPS whenever possible. HTTP connections are unencrypted and require explicit confirmation during login.
- Saved session credentials use Flutter Secure Storage; protection depends on the platform and its configuration.
- Optional device authentication can require local authentication before restoring a saved session on supported devices.
- API key management includes safeguards for the key used by the current session.
- Never include API keys, registration keys or sensitive network details in screenshots, logs or public issue reports.

Device authentication protects access to the application; it does not change Headscale's server-side authorization or replace secure credential storage.

## Contributing

Bug reports, feature suggestions and pull requests are welcome. When reporting an issue, include your HeadDeck version, Headscale version, operating system and steps to reproduce the problem. Remove credentials and sensitive network information before sharing diagnostics.

Before submitting a pull request, format your changes and run `flutter analyze`.

## Disclaimer

HeadDeck is an independent, unofficial project and is not affiliated with, endorsed by or sponsored by Headscale or Tailscale. Headscale, Tailscale and related names and marks belong to their respective owners.

HeadDeck is intended for administrators managing networks they are authorized to access.

## License

HeadDeck App is licensed under the [Apache License 2.0](LICENSE).

## Vulnerability reporting

Please report security vulnerabilities privately as described in [SECURITY.md](SECURITY.md).
