#!/usr/bin/env bash
# Downloads the background music (not committed: media stays out of the repo).
# Every recording is CC0 1.0, checked at the performer's own upload or album page:
#   St. Louis Waltz, Home Sweet Home, Amy Waltz, Homestyle Mandolin: Lucas Gonze, uploaded by the performer
#   Frog in the Well: Lucas Gonze, from "Ghost Solos" (freemusicarchive.org/music/Lucas_Gonze/Ghost_Solos)
#   Adoro Te Devote: Russ Rentler, uploaded by the performer
# The pitch uses only the waltz; the tour uses all six.
set -euo pipefail
cd "$(dirname "$0")"
get() { [ -s "$1" ] || curl -fsSL -o "$1" "https://archive.org/download/$2"; ffprobe -v error -show_entries format=filename,duration -of csv=p=0 "$1"; }
get st-louis-waltz.mp3 StLouisWaltz/LucasGonze-StLouisWaltz.mp3
get home-sweet-home.mp3 LucasGonzeHomeSweetHome/LucasGonze-HomeSweetHome.mp3
get frog-in-the-well.mp3 Ghost_Solos-7799/Lucas_Gonze_-_07_-_Frog_In_The_Well.mp3
get amy-waltz.mp3 AmyWaltzNov122012/Amy-Waltz-Nov-12-2012.mp3
get homestyle-mandolin.mp3 LucasGonzeHomestyleMandolin/LucasGonze-HomestyleMandolin.mp3
get adoro-te-devote.m4a AdoroTeDevote/05AdoroTeDevote1.m4a
