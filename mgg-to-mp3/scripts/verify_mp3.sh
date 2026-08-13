#!/bin/bash
set -euo pipefail

usage() {
  echo "Usage: $0 OUTPUT_DIRECTORY [EXPECTED_COUNT]" >&2
}

if [[ $# -lt 1 || $# -gt 2 ]]; then
  usage
  exit 2
fi

output_dir="$1"
expected_count="${2:-}"

if [[ ! -d "$output_dir" ]]; then
  echo "Output directory does not exist: $output_dir" >&2
  exit 1
fi

for command_name in ffmpeg ffprobe; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "Missing required command: $command_name" >&2
    exit 1
  }
done

files=()
while IFS= read -r -d '' audio_file; do
  files+=("$audio_file")
done < <(find "$output_dir" -maxdepth 1 -type f -iname '*.mp3' -print0 | sort -z)

if [[ ${#files[@]} -eq 0 ]]; then
  echo "No MP3 files found in: $output_dir" >&2
  exit 1
fi

if [[ -n "$expected_count" && ${#files[@]} -ne "$expected_count" ]]; then
  echo "MP3 count mismatch: expected $expected_count, found ${#files[@]}" >&2
  exit 1
fi

total_seconds="0"
for audio_file in "${files[@]}"; do
  codec="$(ffprobe -v error -select_streams a:0 \
    -show_entries stream=codec_name -of default=nw=1:nk=1 "$audio_file")"
  if [[ "$codec" != "mp3" ]]; then
    echo "Not an MP3 stream: $audio_file ($codec)" >&2
    exit 1
  fi

  ffmpeg -hide_banner -loglevel error -i "$audio_file" -f null -
  duration="$(ffprobe -v error -show_entries format=duration \
    -of default=nw=1:nk=1 "$audio_file")"
  total_seconds="$(awk -v total="$total_seconds" -v add="$duration" \
    'BEGIN {printf "%.6f", total + add}')"
  echo "Verified: $audio_file"
done

printf 'Verified MP3 files: %d\nTotal duration: %.3f seconds\n' \
  "${#files[@]}" "$total_seconds"
