# Tap maintenance (biexuxiaoyao/homebrew-tap):
# For every new release of biexuxiaoyao/ccusage-widget, update the three
# release-dependent fields below — `version`, `sha256` (digest from the
# release's *.sha256 asset, bare-filename convention), and `url` (this
# cask interpolates the version into the URL, so in practice only
# `version` and `sha256` change unless the asset naming scheme changes) —
# then verify and push:
#
#   brew fetch --cask ccusage-widget   # downloads + verifies sha256 (gate)
#   brew audit --cask ccusage-widget   # optional style/lint gate
#   brew info --cask ccusage-widget
#
# Signing status (honest note): release zips are ad-hoc signed (codesign -)
# and NOT notarized, matching the main repo README. Depending on the
# quarantine attribute Homebrew applies, Gatekeeper may block first launch;
# right-click CCUsageWidget.app → Open once to allow it. This is expected
# for ad-hoc builds, not a cask defect.
cask "ccusage-widget" do
  version "1.1.0"
  sha256 "19694dc66dada932ee854b3527e1696957b39074365dc88f41729db1467e1324"

  url "https://github.com/biexuxiaoyao/ccusage-widget/releases/download/v#{version}/CCUsageWidget-#{version}-macOS.zip"
  name "CCUsageWidget"
  desc "macOS desktop widget showing Claude Code / ccusage token usage"
  homepage "https://github.com/biexuxiaoyao/ccusage-widget"

  livecheck do
    url :url
    strategy :github_latest
  end

  app "CCUsageWidget.app"

  # Register the launchd refresh job (every 600s), mirroring the repo's
  # scripts/install.sh, so a cask install is self-sufficient.
  #
  # Deliberately uses the `postflight` block (deprecated on Homebrew
  # >= 7.0.22 in favour of `postflight_steps`) instead of migrating: the
  # cask step sandbox runs with a throwaway HOME and blocks the launchd
  # bootstrap XPC, so `launchctl bootstrap` from a `postflight_steps`
  # `run` step fails with "Bootstrap failed: 5: Input/output error"
  # (verified against Homebrew 7.0.22). The block runs inside the brew
  # process itself, unsandboxed, and works on every Homebrew version.
  # The deprecation warning is expected until upstream gives cask steps
  # a sandbox exception for launchd.
  refresh_label = "com.xuyao.ccusage-widget.refresh"
  refresh_script = "/Applications/CCUsageWidget.app/Contents/Resources/refresh-usage.sh"
  refresh_plist = <<~XML
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    \t<key>Label</key>
    \t<string>#{refresh_label}</string>
    \t<key>ProgramArguments</key>
    \t<array>
    \t\t<string>/bin/zsh</string>
    \t\t<string>#{refresh_script}</string>
    \t</array>
    \t<key>StartInterval</key>
    \t<integer>600</integer>
    \t<key>RunAtLoad</key>
    \t<true/>
    \t<key>StandardOutPath</key>
    \t<string>#{Dir.home}/Library/Logs/ccusage-widget-refresh.log</string>
    \t<key>StandardErrorPath</key>
    \t<string>#{Dir.home}/Library/Logs/ccusage-widget-refresh.err.log</string>
    </dict>
    </plist>
  XML

  postflight do
    agents = File.join(Dir.home, "Library", "LaunchAgents")
    logs = File.join(Dir.home, "Library", "Logs")
    plist = File.join(agents, "#{refresh_label}.plist")
    require "fileutils"
    FileUtils.mkdir_p(agents)
    FileUtils.mkdir_p(logs)
    File.write(plist, refresh_plist)

    # Best-effort (re)load; mirrors install.sh's bootout/bootstrap/kickstart.
    # A bootout failure just means the job was not loaded yet.
    system_command "/bin/launchctl",
                   args:         ["bootout", "gui/#{Process.uid}/#{refresh_label}"],
                   must_succeed: false,
                   print_stderr: false
    result = system_command "/bin/launchctl",
                            args:         ["bootstrap", "gui/#{Process.uid}", plist],
                            must_succeed: false,
                            print_stderr: false
    system_command "/bin/launchctl",
                   args:         ["kickstart", "-k", "gui/#{Process.uid}/#{refresh_label}"],
                   must_succeed: false,
                   print_stderr: false
    unless result.success?
      opoo "Could not load the launchd refresh job automatically. Enable it manually with:\n" \
           "  launchctl bootstrap gui/$UID #{plist}"
    end
  end

  # Removes the launchd job and its plist from ~/Library/LaunchAgents
  # (best-effort), then the app itself is removed by the cask uninstaller.
  uninstall launchctl: refresh_label

  zap trash: [
    "~/Library/Logs/ccusage-widget-refresh.log",
    "~/Library/Logs/ccusage-widget-refresh.err.log",
  ]

  caveats <<~EOS
    Signing: the release zip is ad-hoc signed and NOT notarized. If macOS
    blocks first launch, right-click /Applications/CCUsageWidget.app and
    choose Open once (same guidance as the main repo README).

    CCUsageWidget needs Node.js and ccusage on PATH:
      npm install -g ccusage

    This cask registers a launchd refresh job (every 10 minutes) that runs
    /Applications/CCUsageWidget.app/Contents/Resources/refresh-usage.sh.
    To refresh immediately, press Refresh in the app, or run:
      launchctl kickstart -k gui/$UID/com.xuyao.ccusage-widget.refresh

    After installing: right-click the Desktop → Edit Widgets → search
    "ccusage" → drag the widget in. See the README for details.
  EOS
end