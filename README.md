# Chat42

A native AI chat interface for use with local and remote LLMs.

Are you tired of paying monthly subscription fees for AI assistants? Or maybe you just do not want to send your private data, work documents, and ideas to cloud servers?

You might have heard about running AI locally and thought it sounded like something only a hardcore programmer could do. I am here to tell you: forget the complicated guides. Running large language models on your Mac is much easier than you think. Lessons from installing local AI on older and newer Macs show that simpler is always better.

If you have a recent Mac with Apple Silicon (like an M3, M4 or M5 chip), you already own a fantastic machine that is built for AI workloads. You do not need expensive graphics cards or complex coding setups. All you need is **Chat42.**

<img width="912" height="764" alt="Image" src="https://github.com/user-attachments/assets/47fcc1c1-0af9-4c8d-826b-afad644b1edf" />


## Features
Chat42 is a user friendly frontend for AI models that run on your machine or somewhere else (like in the cloud).
- Native macOS app, providing a smooth and polished user experience
- iPhone and iPad app with the same models, presets, and settings
- Supports multiple AI models, allowing to seamlessly switch between models
- Support for English and Dutch languages
- Single interface for connecting to multiple AI models
- Conversation history persistence
- Attach text files, PDFs, and images to a question
- Regenerate a reply, edit and resend an earlier message, delete single messages
- Shows a reasoning model's thought process as it thinks, folded above the answer
- Generates images with image models on a Gateway (OpenAI image models, and local FLUX, SDXL and similar via e.g. mfluxible)
- Export a conversation as Markdown
- System prompt, temperature, and context size configuration
- Dark/light mode support
- Built-in help covering every feature, under Help → Chat42 Help (⌘?)

## Quick Start Guide
Want to get started without having to face technical installations? Just follow these steps:
- Download Chat42.
- Open the downloaded DMG file and drag the Chat42 app to your Applications folder
- Double-click the Chat42 icon to open the app
- Click "Settings"
- Select "MLX"
- Download any of the listed models
- When the download finishes, click "Load", followed by "Done"
- Start a new conversation by clicking the button "New chat"
- Make sure "MLX" is selected in the top bar
- Enter a prompt, such as "Write a haiku about AI"

<img width="912" height="764" alt="Image" src="https://github.com/user-attachments/assets/f0a16e28-4425-4f42-8c9d-c26e93fb94ce" />


## Supported AI Backends
Chat42 is both user friendly and powerful, and supports 2 different kinds of backend, spanning local and cloud models. How cool is that?
<img width="912" height="764" alt="Image" src="https://github.com/user-attachments/assets/d249f48b-eca1-4053-b075-4753ecf90a9d" />

### 2. MLX (Apple Silicon)
MLX is Apple's machine learning framework optimized for Apple Silicon (M1/M2/M3) Macs. It allows for local inference with models downloaded from Hugging Face.

### 3. Gateway
Gateway supports OpenAI-compatible APIs, allowing you to connect to services like OpenAI, LiteLLM, or other compatible services.

## Getting Started

### Prerequisites

- macOS 14 or later
- For MLX: Running on Apple Silicon (M1/M2/M3) Mac

### Configuration

Access settings through the gear icon in the sidebar or with ⌘, — both open the same window.

#### General Settings
- **System Prompt**: Configure a system prompt that will be used for all conversations
- **Temperature**: Adjust the randomness of responses (0.0 to 2.0)
- **Context Size**: How much conversation history to send. Older turns are dropped
  once the estimate passes this, so a long chat keeps working instead of failing.

#### Gateway Settings
- **Base URL**: Set the URL for your Gateway service (e.g., `https://api.openai.com`)
- **API Key**: Enter your API key for authentication. It is stored in the macOS
  Keychain, never in preferences.
- **Test Connection**: Verify that the Gateway service is reachable

#### MLX Settings
- **Model Selection**: Choose from a curated list spanning 0.4 GB to 40 GB (Qwen 3,
  Llama 3.2/3.3, Gemma 3, Mistral, GPT-OSS, DeepSeek R1 Distill, plus coder variants)
- **Download**: Download models directly from Hugging Face. A download in progress
  can be cancelled.
- **Load**: Load a downloaded model for use in conversations
- **Unload**: Unload the currently loaded model

## Adding Models

### MLX Models
1. In Settings → MLX, select a model from the bundled list
2. Click "Download" to download the model from Hugging Face
3. Once downloaded, click "Load" to load the model into memory
4. The model will be ready for use in conversations

### Gateway Models
1. Configure the Gateway URL and API key in Settings → Gateway
2. Test the connection to verify the service is reachable
3. The app will automatically fetch available models from the Gateway service

## Usage

1. Select an AI backend from the sidebar (MLX or Gateway)
2. Choose a model from the available list
3. Start a new conversation by typing in the input field
4. View conversation history in the sidebar
5. Adjust settings as needed through the Settings menu

Help → Chat42 Help (⌘?) opens a window covering each part of the app — backends,
conversations, attachments, pinned documents, comparison, presets, the menu bar and
hotkey, the context meter, every settings pane, the keyboard shortcuts, where data is
kept, and what the error messages mean. It is localized alongside the rest of the UI,
so its content lives in `Chat42/Resources/*.lproj/Localizable.strings` under the
`help.` namespace and the structure lives in `Chat42/Sources/Views/HelpView.swift`.

### Attachments

Drag a file onto the composer, or use the paperclip. Text files and PDFs are
extracted and stay with the conversation, so follow-up questions about a document
still work. Images are sent to vision-capable models on Gateway; MLX does not accept
them.

Limits: 10 MB per image, 25 MB per document. Very long extracted text is truncated
with a note rather than silently sent in full.

### Message actions

Right-click any message:

| Action | |
|---|---|
| Copy | Copies the message text |
| Edit | User messages only — rewrites it and re-runs the conversation from that point |
| Regenerate | Newest reply only (⌘R) — asks again from the same question |
| Delete | Removes a single message |

## Building from source

Only the Xcode Command Line Tools are required; Xcode itself is optional.

```sh
swift build -c release          # compile
swift test                      # run the test suite
./build.sh                      # assemble build/Chat42.app
./package.sh                    # create and notarize Chat42.dmg
```

`build.sh` signs with a "Developer ID Application" identity if one is in your
keychain, and ad-hoc otherwise. An ad-hoc bundle runs on your own machine but
cannot be notarized, and Gatekeeper will refuse it elsewhere.

To notarize, set either `NOTARY_PROFILE` (from `xcrun notarytool store-credentials`)
or `NOTARY_APPLE_ID` + `NOTARY_TEAM_ID` + `NOTARY_PASSWORD` before running
`package.sh`.

Before opening a pull request:

```sh
swift format lint --recursive --strict Chat42/Sources Tests
./scripts/check-localization.sh
```

There are two build definitions and they must stay in step: `Package.swift` (used
by `build.sh`) and `project.yml` (used by XcodeGen for the Xcode project). Compiler
settings are duplicated in both on purpose — change one, change the other.

The iOS app (`Chat42iOS` target, `Chat42-iOS` scheme) compiles the same code from a
different angle: `Chat42/Sources/Core` holds everything platform-neutral (models,
services, `AppState`), `Chat42/Sources/Shared` the views that compile on both
platforms, and `Chat42/Sources/{Views,iOS}` the per-platform views. Where a shared
view genuinely differs, it uses `#if canImport(AppKit)`/`UIKit` at the seam rather
than forking the file — the pasteboard, file pickers, and save panels go through
those branches, so streaming, context trimming, and presets are single-sourced.
`Package.swift` excludes `iOS/`; the macOS Xcode target excludes it too.

```sh
xcodegen generate
xcodebuild -scheme Chat42-iOS -destination 'platform=iOS Simulator,name=iPhone 17' build
```

Bundle metadata is the exception: `Chat42/Resources/Info.plist` is the single place
it is declared. Display name, copyright, minimum system version, the version numbers
and the `NSServices` entry all live there and nowhere else. The iOS app keeps its
metadata in the sibling `Info-iOS.plist`, which is hand-maintained the same way —
the version numbers move with the macOS plist on every release.

That is deliberate. `project.yml` used to declare the plist under `info:`, which made
`xcodegen generate` *rewrite* it from the handful of properties listed there —
silently deleting the `NSServices` block ("Ask Chat42") and resetting the version to
`1.0` / `1`. It now points at the file with `INFOPLIST_FILE` instead, and `build.sh`
only substitutes the `$(...)` build variables Xcode would. Don't restate a value from
the plist in either build definition; it drifts, and for a while it had.

### App icon

The icon is an Icon Composer bundle at `Chat42/Resources/AppIcon.icon`. Both it and
the flat PNG fallback are generated — don't hand-edit either:

```sh
python3 design/AppIcon/generate.py
```

`build.sh` compiles the `.icon` with `actool` when Xcode is present, which is what
produces the Liquid Glass material and the dark and tinted variants. With only the
Command Line Tools it falls back to `iconutil` and the committed PNGs, so the build
still works — just without the dynamic material. See `design/AppIcon/README.md`.

## Troubleshooting

### "Chat42 cannot be opened because Apple cannot check it for malicious software"
The build you downloaded was not notarized. Get a release DMG, or build from source
and run it locally.

### MLX Issues
- Ensure you're running on Apple Silicon (M1/M2/M3) Mac
- Check that models are downloaded before trying to load them
- Verify sufficient disk space for model downloads

### Gateway Issues
- Verify the Gateway URL and API key in Settings → Gateway
- Check that the service is accessible from your network
- Ensure the API key has proper permissions
- Some reasoning-tier models reject an explicit temperature; Chat42 retries without
  it automatically

## Privacy Policy

Chat42 does not collect or transmit any personal data. All conversations and model usage occur locally on your device. When connecting to external services (like API endpoints), data is transmitted according to the privacy policies of those services.

Conversations are stored in `~/Library/Application Support/Chat42/`. The Gateway API
key is stored in the macOS Keychain. The bytes of files you attach are never written
to disk; extracted text is kept with the conversation so follow-up questions work.
