cask "ccusage-widget" do
  version "1.0.1"
  sha256 "be8c6ec551abca1efe8541824c425c8bec6c174c55dacfc36add02928d7e22ec"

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
  # `postflight_steps` is the current stanza (Homebrew >= 7.0.22);
  # the deprecated `postflight` block keeps older Homebrew working.
  # Feature-detect instead of comparing HOMEBREW_VERSION: dev checkouts
  # report e.g. "7.0.22-76-g445fba2", which Gem::Version treats as a
  # prerelease of 7.0.22 and would pick the wrong branch.
  refresh_label = "com.xuyao.ccusage-widget.refresh"
  refresh_script = "/Applications/CCUsageWidget.app/Contents/Resources/refresh-usage.sh"
  # The cask sandbox child runs with HOME pointing at a throwaway directory,
  # so "~/..." inside steps resolves to the fake home. Anchor everything to
  # the real home: `base: :home` for step paths, and Dir.home (evaluated in
  # the parent process when the cask loads) inside the shell snippet.
  refresh_plist_path = "#{Dir.home}/Library/LaunchAgents/#{refresh_label}.plist"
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
  refresh_shell = <<~SH
    launchctl bootout "gui/$(id -u)/#{refresh_label}" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "#{refresh_plist_path}"
    launchctl kickstart -k "gui/$(id -u)/#{refresh_label}" 2>/dev/null || true
  SH

  if respond_to?(:postflight_steps)
    postflight_steps do
      mkdir_p "Library/Logs", base: :home
      write_file "Library/LaunchAgents/#{refresh_label}.plist", refresh_plist, base: :home
      # bootstrap's exit status decides success; bootout/kickstart are
      # best-effort. A real failure should surface, not be swallowed.
      run "/bin/zsh", args: ["-c", refresh_shell], must_succeed: true, print_stderr: false
    end
  else
    postflight do
      agents = File.join(Dir.home, "Library", "LaunchAgents")
      logs = File.join(Dir.home, "Library", "Logs")
      plist = File.join(agents, "#{refresh_label}.plist")
      require "fileutils"
      FileUtils.mkdir_p(agents)
      FileUtils.mkdir_p(logs)
      File.write(plist, refresh_plist)
      # Best-effort (re)load; mirrors install.sh's bootout/bootstrap/kickstart.
      system_command "/bin/launchctl",
                     args:         ["bootout", "gui/#{Process.uid}/#{refresh_label}"],
                     must_succeed: false,
                     print_stderr: false
      system_command "/bin/launchctl",
                     args:         ["bootstrap", "gui/#{Process.uid}", plist],
                     must_succeed: false,
                     print_stderr: false
      system_command "/bin/launchctl",
                     args:         ["kickstart", "-k", "gui/#{Process.uid}/#{refresh_label}"],
                     must_succeed: false,
                     print_stderr: false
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
