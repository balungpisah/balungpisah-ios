# Balungpisah iOS

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org/)

Balungpisah is an independent civic initiative. This repository contains the **iOS client**, a native application built with pure Swift to facilitate public accountability.

## About the App
The iOS app allows citizens to interact with the Balungpisah ecosystem:
* **Citizen Reports:** Capture and document public service failures.
* **Traceability:** View progress reports directly from government entities.
* **Community Validation:** Participate in deciding when an issue is closed.

## Tech Stack
* **Language:** Swift (SwiftUI)
* **Architecture:** MVVM
* **Network:** URLSession + SSE (Server-Sent Events)

## Getting Started

### 1. Clone the repository
`git clone https://github.com/balungpisah/balungpisah-ios.git`

### 2. Configuration (Mandatory)
For security and privacy, the local configuration file is ignored by Git. 
1. Navigate to `BalungPisah/Shared/`.
2. Copy `AppConfig.template.swift` to a new file named `AppConfig.swift`.
3. Open `AppConfig.swift` and fill in your specific Logto credentials and server endpoints.

### 3. Run the project
Open `BalungPisah.xcodeproj` in Xcode and build for your simulator or device.

## Contributing
We welcome all contributors. To protect your privacy, ensure you do not commit any personal `xcuserdata` or local configuration keys. Always use `AppConfig.template.swift` as a reference.

## Licensing
This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---
*Government reports progress. Citizens decide resolution.*