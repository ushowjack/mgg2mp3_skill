#!/bin/bash
set -euo pipefail
shopt -s nullglob

usage() {
  cat >&2 <<'EOF'
Usage:
  mgg_to_mp3.sh --input FILE_OR_DIRECTORY --output DIRECTORY --um UM_BINARY
                 [--bitrate 320k] [--overwrite]

The directory mode processes .mgg files directly inside that directory.
Source files are never modified or removed.
EOF
}

input=""
output_dir=""
um_binary=""
bitrate="320k"
overwrite=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --input)
      input="${2:-}"
      shift 2
      ;;
    --output)
      output_dir="${2:-}"
      shift 2
      ;;
    --um)
      um_binary="${2:-}"
      shift 2
      ;;
    --bitrate)
      bitrate="${2:-}"
      shift 2
      ;;
    --overwrite)
      overwrite=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage
      exit 2
      ;;
  esac
done

if [[ -z "$input" || -z "$output_dir" || -z "$um_binary" ]]; then
  usage
  exit 2
fi

for command_name in ffmpeg ffprobe; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "Missing required command: $command_name" >&2
    exit 1
  }
done

if [[ ! -x "$um_binary" ]]; then
  echo "um binary is not executable: $um_binary" >&2
  exit 1
fi

if [[ -f "$input" ]]; then
  input_dir="$(cd "$(dirname "$input")" && pwd -P)"
  input="$input_dir/$(basename "$input")"
elif [[ -d "$input" ]]; then
  input="$(cd "$input" && pwd -P)"
else
  echo "Input does not exist: $input" >&2
  exit 1
fi

mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd -P)"

sources=()
if [[ -f "$input" ]]; then
  case "${input##*.}" in
    mgg|MGG) sources+=("$input") ;;
    *)
      echo "Input file is not .mgg: $input" >&2
      exit 1
      ;;
  esac
else
  while IFS= read -r -d '' source_path; do
    sources+=("$source_path")
  done < <(find "$input" -maxdepth 1 -type f \( -iname '*.mgg' \) -print0 | sort -z)
fi

if [[ ${#sources[@]} -eq 0 ]]; then
  echo "No .mgg files found." >&2
  exit 1
fi

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/mgg-to-mp3.XXXXXX")"
trap 'rm -rf "$temp_dir"' EXIT
decrypt_dir="$temp_dir/decrypted"
encode_dir="$temp_dir/encoded"
mkdir -p "$decrypt_dir" "$encode_dir"

# Load the QQ Music key store only once. Directory input is substantially faster
# this way, while every decrypted and encoded file is still validated below.
"$um_binary" --input "$input" --output "$decrypt_dir"

converted=0
for source_path in "${sources[@]}"; do
  filename="$(basename "$source_path")"
  base="${filename%.*}"
  decrypted_path="$decrypt_dir/$base.ogg"
  encoded_path="$encode_dir/$base.mp3"
  final_path="$output_dir/$base.mp3"

  if [[ -e "$final_path" && "$overwrite" -ne 1 ]]; then
    echo "Output already exists: $final_path" >&2
    exit 1
  fi

  if [[ ! -s "$decrypted_path" ]]; then
    echo "Decryptor produced no OGG file for: $source_path" >&2
    exit 1
  fi

  decrypted_codec="$(ffprobe -v error -select_streams a:0 \
    -show_entries stream=codec_name -of default=nw=1:nk=1 "$decrypted_path")"
  case "$decrypted_codec" in
    vorbis|opus) ;;
    *)
      echo "Invalid decrypted audio codec for $source_path: $decrypted_codec" >&2
      exit 1
      ;;
  esac
  ffmpeg -hide_banner -loglevel error -i "$decrypted_path" -f null -

  artist=""
  title="$base"
  if [[ "$base" == *-* ]]; then
    artist="${base%%-*}"
    title="${base#*-}"
  fi

  ffmpeg -hide_banner -loglevel error -i "$decrypted_path" \
    -map 0:a:0 -map_metadata 0 \
    -c:a libmp3lame -b:a "$bitrate" -id3v2_version 3 \
    -metadata artist="$artist" -metadata title="$title" \
    "$encoded_path"

  encoded_codec="$(ffprobe -v error -select_streams a:0 \
    -show_entries stream=codec_name -of default=nw=1:nk=1 "$encoded_path")"
  if [[ "$encoded_codec" != "mp3" ]]; then
    echo "Invalid MP3 output for $source_path: $encoded_codec" >&2
    exit 1
  fi
  ffmpeg -hide_banner -loglevel error -i "$encoded_path" -f null -

  if [[ "$overwrite" -eq 1 ]]; then
    mv -f "$encoded_path" "$final_path"
  else
    mv "$encoded_path" "$final_path"
  fi
  converted=$((converted + 1))
  echo "Converted: $final_path"
done

echo "Converted and verified: $converted/${#sources[@]}"
