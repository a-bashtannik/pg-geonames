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
    wget "$BASE_URL/$file"

    # Extract if it's a zip file
    if [ "${file##*.}" = "zip" ]; then
        echo "Extracting $file..."
        unzip -q "$file"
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