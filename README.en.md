<div align="center">

<img src="Sortik/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="180" alt="Sortik icon">

# Sortik

### Bring order to your music collection with one click

Sortik automatically organizes audio files by artist and album  
and neatly cleans up empty folders left behind.

[Download the latest version](../../releases/latest) · [Features](#features) · [Installation](#installation)

**English** · [Русский](README.md)

</div>

![Sortik organizing a music collection](docs/sortik-screenshot.png)

---

## Features

### Every track in its place

Choose a music folder and Sortik will read the metadata and create a clear
structure that is easy to browse in Finder and works with any music player.

```text
Artist/
└── Album/
    └── Track.mp3
```

- Sorting by artist and album metadata.
- Support for large libraries and nested folders.
- Real-time progress.
- The operation can be stopped safely.
- Existing files with matching names are never overwritten.

### Popular audio formats

| Format | Metadata |
|---|---|
| MP3 | ID3 |
| FLAC | Xiph/Vorbis Comments |
| WAV | Available embedded metadata |
| ALAC / M4A | Apple and QuickTime metadata |

FLAC files are handled just like MP3 files: when the required tags are present,
each track is placed in its artist and album folder.

### Multiple artists

When a track contains multiple artists, Sortik uses only the first one. Common
separators are supported: `;`, `,`, `/`, `&`, `feat.`, `ft.` and `featuring`.

For example:

```text
Eminem feat. Rihanna → Eminem/Album
```

### Compilations

Tracks marked as compilations are kept separately:

```text
Compilation/Album
```

With the Russian interface:

```text
Сборники/Альбом
```

### Files without metadata

Files are never lost when metadata is missing:

```text
Unknown Artist/
└── Unknown Album/
```

### A native macOS experience

- Liquid Glass design on macOS 26.
- A compatible translucent interface on macOS 14–15.
- Light, dark and automatic themes.
- English and Russian interfaces.
- Music is organized directly inside the selected folder by default.
- A separate destination folder can be selected in Settings.

## System requirements

- macOS 14 Sonoma or later.
- Apple Silicon or Intel Mac.

Sortik is distributed as a Universal application supporting both `arm64` and
`x86_64`.

## Installation

1. Open the [Releases](../../releases/latest) page.
2. Download `Sortik-1.0.zip`.
3. Extract the archive.
4. Move `Sortik.app` to the **Applications** folder.

### First launch

The current build uses a local ad-hoc signature and is not notarized by Apple.
Because of this, macOS may block Sortik the first time it is opened.

1. Try to open `Sortik.app`.
2. Open **System Settings → Privacy & Security**.
3. Click **Open Anyway**.
4. Confirm with your password or Touch ID.

Sortik will open normally after this initial confirmation.

> Download the application only from the official repository. Do not disable
> Gatekeeper completely.

## Privacy

Sortik works entirely on your Mac:

- no music files are uploaded to a server;
- no analytics are collected;
- no account is required;
- only the folder selected by the user is processed.

## Important

Automatic artist, album and compilation detection depends on the metadata
stored in each file. If tags are missing or incorrect, the track will be placed
in the appropriate “Unknown” folder.

---

<div align="center">

**Sortik** — simple music organization for macOS.

</div>
