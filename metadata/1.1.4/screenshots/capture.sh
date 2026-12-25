#!/bin/zsh
# App screens for the App Store images: ./capture.sh SIMULATOR_UDID [folder] [screen...]   (install a Debug build first; iPhone Duo inner screen: DISPLAY_ARG=--display=3)
D=$1; O=${0:A:h}/raw/${2:-iphone}; mkdir -p $O; B=giusscos.TomaTask
BASE=(-bypassPaywall -seedScreenshotData -hasCompletedOnboarding YES -whatsNewLastSeenVersion 1.1.4-2 -progressiveGoalMinutes 45 -fakeCoach -AppleLanguages '(en)' -AppleLocale en_US)
typeset -A S=(
  timer '-screenshotRemaining 754 -screenshotPhase 1080'
  checkin '-screenshotRemaining 1 -screenshotPhase 1080 -screenshotCheckIn'
  struggle '-screenshotRemaining 421 -screenshotPhase 1080 -screenshotStruggle'
  plan '-screenshotTab classic -screenshotPlan'
  classic '-screenshotTab classic -screenshotOpenTimer'
  stats '-screenshotTab statistics'
  settings '-screenshotTab settings')
xcrun simctl status_bar $D override --time 9:41 --batteryState discharging --batteryLevel 100 --wifiBars 3 --cellularBars 4 >/dev/null
for s in ${${@:3}:-timer checkin struggle plan classic stats settings}; do for k in ${=s}; do
  xcrun simctl terminate $D $B 2>/dev/null; xcrun simctl launch $D $B $BASE ${=S[$k]} >/dev/null; sleep 11
  xcrun simctl io $D screenshot ${=DISPLAY_ARG} $O/$k.png 2>/dev/null && echo $k || echo "FAILED $k"
done; done
