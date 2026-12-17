cask "xlock" do
  version "2.0.0"
  sha256 "3444bfc0ad004eb36aa5595b905e025b6f74c9e42f4a97884ab03196635495db"

  url "https://github.com/shubhransh-gupta/xlock/releases/download/v#{version}/XLock-#{version}.pkg"
  name "X Lock"
  desc "Lock keyboard & mouse behind Clear Glass or Live Glass for AI botsitting"
  homepage "https://github.com/shubhransh-gupta/xlock"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  pkg "XLock-#{version}.pkg"

  uninstall pkgutil: "com.shubhranshgupta.xlock",
            quit:    "com.shubhranshgupta.xlock"

  zap trash: [
    "~/Library/Application Support/XLock",
    "~/Library/Application Support/com.shubhranshgupta.xlock",
    "~/Library/Caches/com.shubhranshgupta.xlock",
    "~/Library/Containers/com.shubhranshgupta.xlock",
    "~/Library/Preferences/com.shubhranshgupta.xlock.plist",
  ]
end
