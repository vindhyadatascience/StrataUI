import Foundation

/// Where a Linux package is built: on this Linux machine, or in a container that has the GTK and
/// libadwaita headers. The package's and the output directory have the same paths in both.
struct TepLinuxEnvironment {
    static let defaultImage = "swift:6.4.2-noble"

    /// nil on a Linux machine of the package's architecture.
    let baseImage: String?
    let platform: String
    let mounts: [String]
    let workingDirectory: String

    init(options: TepPackageOptions, spec: TepTargetSpec, isNative: Bool) {
        let chosen = options.containerImage.flatMap { $0.isEmpty ? nil : $0 }
        baseImage = chosen ?? (isNative ? nil : Self.defaultImage)
        platform = spec.arch == .arm64 ? "linux/arm64" : "linux/amd64"
        workingDirectory = Self.absolute(options.packagePath)
        var mounts = [workingDirectory]
        for path in [Self.absolute(options.outputDir)] + Self.localDependencies(of: workingDirectory)
        where !mounts.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
            mounts.append(path)
        }
        self.mounts = mounts
    }

    /// Foundation's own standardizing turns `/private/tmp` into `/tmp`, which is another directory
    /// in the container.
    static func absolute(_ path: String) -> String {
        let full = path.hasPrefix("/") ? path : "\(FileManager.default.currentDirectoryPath)/\(path)"
        var parts: [Substring] = []
        for part in full.split(separator: "/") where part != "." {
            if part == ".." { _ = parts.popLast() } else { parts.append(part) }
        }
        return "/" + parts.joined(separator: "/")
    }

    /// The directories of `.package(path:)` dependencies, and of theirs: the container needs them too.
    static func localDependencies(of package: String) -> [String] {
        var found: [String] = []
        var remaining = [package]
        while let directory = remaining.popLast() {
            guard let manifest = try? String(contentsOfFile: "\(directory)/Package.swift", encoding: .utf8) else { continue }
            for match in manifest.matches(of: #/\.package\(\s*(?:name:\s*"[^"]*",\s*)?path:\s*"([^"]+)"/#) {
                let written = String(match.1)
                let path = absolute(written.hasPrefix("/") ? written : "\(directory)/\(written)")
                if path != package, !found.contains(path) {
                    found.append(path)
                    remaining.append(path)
                }
            }
        }
        return found
    }

    /// The base image with what TepUI apps build against and the packaging tools.
    var image: String? {
        baseImage.map { base in
            "tepui-linux-builder:" + String((base + "-" + platform).map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == ".") ? $0 : "-" }.suffix(120))
        }
    }

    static func dockerfile(baseImage: String) -> String {
        """
        FROM \(baseImage)
        RUN apt-get update && apt-get install -y --no-install-recommends \\
            libgtk-4-dev libadwaita-1-dev dpkg-dev desktop-file-utils librsvg2-common \\
            adwaita-icon-theme gsettings-desktop-schemas curl ca-certificates file zsync \\
            && rm -rf /var/lib/apt/lists/*
        # Without FUSE, AppImages unpack themselves to run.
        ENV APPIMAGE_EXTRACT_AND_RUN=1
        RUN curl -fsSL -o /usr/local/bin/appimagetool \\
            "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-$(uname -m).AppImage" \\
            && chmod +x /usr/local/bin/appimagetool

        """
    }

    func prepareCommand(dockerfileDirectory: String) -> TepPlannedCommand? {
        guard let image else { return nil }
        return TepPlannedCommand(
            executable: "docker",
            arguments: ["build", "--platform", platform, "-t", image, dockerfileDirectory],
            description: "Prepare the Linux build container (the first time takes a few minutes)"
        )
    }

    func command(_ executable: String, _ arguments: [String], environment: [String: String] = [:], description: String) -> TepPlannedCommand {
        guard let image else {
            return TepPlannedCommand(executable: executable, arguments: arguments, environment: environment, description: description)
        }
        return TepPlannedCommand(
            executable: "docker",
            arguments: ["run", "--rm", "--platform", platform]
                + mounts.flatMap { ["-v", "\($0):\($0)"] }
                + ["-w", workingDirectory]
                + environment.sorted { $0.key < $1.key }.flatMap { ["-e", "\($0.key)=\($0.value)"] }
                + [image, executable] + arguments,
            description: description
        )
    }
}

/// The script that collects a built app: the binary with its resources beside it, the Swift
/// libraries and, for an AppImage, GTK.
enum TepLinuxStaging {
    static func quoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func script(
        buildArguments: [String], product: String, name: String, appDirectory: String, libraryDirectory: String,
        controlFile: String?, bundlesGTKIn shareDirectory: String?
    ) -> String {
        """
        #!/bin/bash
        # Made by `tepui package`.
        set -euo pipefail
        BIN_DIR="$(swift \(buildArguments.map(quoted).joined(separator: " ")) --show-bin-path)"
        PRODUCT=\(quoted(product))
        NAME=\(quoted(name))
        APP=\(quoted(appDirectory))
        LIB=\(quoted(libraryDirectory))
        CONTROL=\(quoted(controlFile ?? ""))
        SHARE=\(quoted(shareDirectory ?? ""))

        """ + #"""
        rm -rf "$APP" "$LIB"
        mkdir -p "$APP" "$LIB"
        install -m755 "$BIN_DIR/$PRODUCT" "$APP/$NAME"
        # `Bundle.module` looks for a target's resources beside the binary.
        for resources in "$BIN_DIR"/*.resources "$BIN_DIR"/*.bundle; do
            if [ -e "$resources" ]; then cp -R "$resources" "$APP/"; fi
        done

        # "name path" of every library the given files load.
        libraries() { ldd "$@" 2>/dev/null | awk '$2 == "=>" && $3 ~ /^\// { print $1, $3 }' | sort -u; }

        SWIFT_CORE="$(libraries "$BIN_DIR/$PRODUCT" | awk '$1 == "libswiftCore.so" { print $2 }')"
        libraries "$BIN_DIR/$PRODUCT" | while read -r library path; do
            case "$path" in
                "${SWIFT_CORE%/*}"/lib*|"$BIN_DIR"/*) cp -L "$path" "$LIB/$library" ;;
            esac
        done

        if [ -n "$CONTROL" ]; then
            # The packages that have the other libraries, with the versions this build needs.
            if command -v dpkg-shlibdeps >/dev/null; then
                WORK="$(mktemp -d)"
                mkdir "$WORK/debian"
                printf 'Source: app\n\nPackage: app\nArchitecture: any\n' > "$WORK/debian/control"
                DEPENDS="$(cd "$WORK" && dpkg-shlibdeps -O --ignore-missing-info -l"$LIB" "$APP/$NAME" "$LIB"/*.so* 2>/dev/null \
                    | sed -n 's/^shlibs:Depends=//p')" || DEPENDS=""
                rm -rf "$WORK"
                # The app uses GTK 4.10 and libadwaita 1.5 even where the library's symbols don't say so.
                if [ -n "$DEPENDS" ]; then
                    sed -i "s|^Depends: .*|Depends: $DEPENDS, libgtk-4-1 (>= 4.10), libadwaita-1-0 (>= 1.5), ca-certificates|" "$CONTROL"
                fi
            fi
            chmod 755 "$(dirname "$CONTROL")"
            sed -i "/^Installed-Size:/d; s|^Architecture: .*|&\nInstalled-Size: $(du -sk "$LIB" | cut -f1)|" "$CONTROL"
        fi

        if [ -n "$SHARE" ]; then
            # Libraries every desktop has, and which must match its drivers or C library
            # (https://github.com/AppImage/pkg2appimage/blob/master/excludelist).
            on_every_desktop() {
                case "$1" in
                    ld-linux*|libc.so*|libm.so*|libdl.so*|libpthread.so*|librt.so*|libresolv.so*|libmvec.so*|libnss_*|libutil.so*) ;;
                    libstdc++.so*|libgcc_s.so*|libGL.so*|libEGL.so*|libGLX.so*|libGLdispatch.so*|libOpenGL.so*|libdrm.so*|libgbm.so*) ;;
                    libX11.so*|libX11-xcb.so*|libxcb.so*|libwayland-client.so*|libfontconfig.so*|libfreetype.so*|libharfbuzz.so*) ;;
                    libfribidi.so*|libthai.so*|libexpat.so*|libz.so*|libcom_err.so*|libgpg-error.so*|libp11-kit.so*|libgmp.so*|libuuid.so*) ;;
                    *) return 1 ;;
                esac
            }
            bundle() {
                libraries "$@" | while read -r library path; do
                    if ! on_every_desktop "$library" && [ ! -e "$LIB/$library" ]; then cp -L "$path" "$LIB/$library"; fi
                done
            }
            bundle "$BIN_DIR/$PRODUCT"

            # The image formats that GdkPixbuf loads as plugins (SVG among them). Named without a
            # directory in the list, they are found like any library.
            LOADERS="$(pkg-config --variable=gdk_pixbuf_moduledir gdk-pixbuf-2.0)"
            QUERY="$(pkg-config --variable=gdk_pixbuf_query_loaders gdk-pixbuf-2.0)"
            if ls "$LOADERS"/*.so >/dev/null 2>&1; then
                cp -L "$LOADERS"/*.so "$LIB/"
                bundle "$LOADERS"/*.so
                "$QUERY" | sed "s|$LOADERS/||" > "$LIB/loaders.cache"
            fi

            mkdir -p "$SHARE/glib-2.0/schemas" "$SHARE/icons"
            cp /usr/share/glib-2.0/schemas/org.gtk.gtk4.*.xml "$SHARE/glib-2.0/schemas/"
            cp /usr/share/glib-2.0/schemas/org.gnome.desktop.* "$SHARE/glib-2.0/schemas/" 2>/dev/null || true
            glib-compile-schemas "$SHARE/glib-2.0/schemas"
            # GdkPixbuf knows by it that an icon is an SVG. Not every system has it.
            if [ -e /usr/share/mime/mime.cache ]; then
                mkdir -p "$SHARE/mime"
                cp /usr/share/mime/mime.cache "$SHARE/mime/"
            fi
            for theme in Adwaita hicolor; do
                if [ -d "/usr/share/icons/$theme" ]; then cp -R "/usr/share/icons/$theme" "$SHARE/icons/"; fi
            done
        fi
        echo "staged $(ls "$LIB" | wc -l) libraries and $(find "$APP" -maxdepth 1 \( -name '*.resources' -o -name '*.bundle' \) | wc -l) resource bundles"

        """#
    }

    /// What software centers show about the app.
    static func metainfo(id: String, name: String, version: String, date: String) -> String {
        func escaped(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        }
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <component type="desktop-application">
          <id>\(escaped(id))</id>
          <metadata_license>CC0-1.0</metadata_license>
          <project_license>LicenseRef-proprietary</project_license>
          <name>\(escaped(name))</name>
          <summary>\(escaped(name)) for Linux</summary>
          <description>
            <p>\(escaped(name)) is a native Linux app.</p>
          </description>
          <launchable type="desktop-id">\(escaped(id)).desktop</launchable>
          <releases>
            <release version="\(escaped(version))" date="\(date)"/>
          </releases>
          <content_rating type="oars-1.1"/>
        </component>

        """
    }

    /// For an app without an icon: AppImages and software centers require one.
    static let placeholderIcon = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128"><rect x="8" y="8" width="112" height="112" rx="24" fill="#3584e4"/></svg>

    """

    static func appRun(name: String, id: String) -> String {
        """
        #!/bin/sh
        HERE="$(dirname "$(readlink -f "$0")")"
        export LD_LIBRARY_PATH="$HERE/usr/lib:${LD_LIBRARY_PATH:-}"
        export XDG_DATA_DIRS="$HERE/usr/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
        export GSETTINGS_SCHEMA_DIR="$HERE/usr/share/glib-2.0/schemas"
        export GDK_PIXBUF_MODULE_FILE="$HERE/usr/lib/loaders.cache"
        # The system's modules are made for the system's GLib.
        export GIO_MODULE_DIR="$HERE/usr/lib/gio-modules"
        # Distributions keep the certificates for https in different places.
        for certificates in /etc/ssl/certs/ca-certificates.crt /etc/pki/tls/certs/ca-bundle.crt /etc/ssl/ca-bundle.pem; do
            if [ -z "${URLSessionCertificateAuthorityInfoFile:-}" ] && [ -e "$certificates" ]; then
                export URLSessionCertificateAuthorityInfoFile="$certificates"
            fi
        done
        export TEPUI_APP_ID="\(id)"
        exec "$HERE/usr/bin/\(name)" "$@"

        """
    }
}
