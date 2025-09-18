#!/bin/sh

# GeoNames Data Downloader
# Downloads and extracts geonames data using built-in Linux commands

set -e

BASE_URL="https://download.geonames.org/export/dump"
STORAGE_DIR="/storage/geonames"

echo "=== GeoNames Data Downloader ==="
echo "Target directory: $STORAGE_DIR"

# Create storage directory
mkdir -p "$STORAGE_DIR"
cd "$STORAGE_DIR"

# Files to download - focus on core geographic data
FILES="allCountries.zip alternateNamesV2.zip countryInfo.txt admin1CodesASCII.txt admin2Codes.txt iso-languagecodes.txt timeZones.txt"

# Download and extract files
for file in $FILES; do
    echo "Downloading $file..."

    # Remove existing file and any extracted versions to avoid conflicts
    echo "Cleaning up existing files..."
    rm -f "$file"
    # Also remove potential extracted files for zip archives
    if [ "${file##*.}" = "zip" ]; then
        basename_no_ext="${file%.*}"
        rm -f "${basename_no_ext}.txt"
    fi

    wget "$BASE_URL/$file"

    # Extract if it's a zip file
    if [ "${file##*.}" = "zip" ]; then
        echo "Extracting $file..."
        unzip -o -q "$file"  # -o flag overwrites existing files without prompting
        rm "$file"
        echo "Extracted and removed: $file"
    fi
done

echo ""
echo "=== Download Complete ==="
echo "Files in $STORAGE_DIR:"
ls -lh "$STORAGE_DIR"

echo ""
echo "✅ All files downloaded successfully!"