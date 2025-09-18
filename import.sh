#!/bin/bash

# GeoNames Data Importer
# Imports downloaded GeoNames data into PostgreSQL database
# Run this script after downloading data with download.sh

set -e

# Database connection parameters
STORAGE_DIR="/storage/geonames"
PGHOST="${POSTGRES_HOST:-postgres}"
PGDATABASE="${POSTGRES_DB}"
PGUSER="${POSTGRES_USER}"
PGPASSWORD="${POSTGRES_PASSWORD}"

export PGHOST PGDATABASE PGUSER PGPASSWORD

echo "=== GeoNames Data Importer ==="
echo "Database: $PGDATABASE at $PGHOST"
echo "Storage: $STORAGE_DIR"
echo ""

# Check if data files exist
if [ ! -d "$STORAGE_DIR" ]; then
    echo "❌ Error: Storage directory $STORAGE_DIR not found"
    echo "Please run the download script first"
    exit 1
fi

cd "$STORAGE_DIR"

# Wait for database to be ready
echo "Waiting for database connection..."
until pg_isready -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE"; do
    echo "  Database not ready, waiting 2 seconds..."
    sleep 2
done
echo "✅ Database connection established"
echo ""

# Function to execute SQL and show progress
execute_sql() {
    local description="$1"
    local sql="$2"
    echo "📝 $description..."
    psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "$sql"
    echo "✅ $description completed"
    echo ""
}

# Optimize PostgreSQL for bulk import (session-level settings only)
echo "⚙️  Optimizing database for bulk import..."
execute_sql "Setting import optimizations" "
    SET synchronous_commit = off;
    SET commit_delay = 100000;
    SET commit_siblings = 5;
"

# Truncate tables before import (fresh data)
echo "🗑️  Truncating existing data..."
execute_sql "Truncating tables" "
    TRUNCATE TABLE alternate_names CASCADE;
    TRUNCATE TABLE admin2_codes CASCADE;
    TRUNCATE TABLE admin1_codes CASCADE;
    TRUNCATE TABLE country_info CASCADE;
    TRUNCATE TABLE language_codes CASCADE;
    TRUNCATE TABLE timezones CASCADE;
    TRUNCATE TABLE geonames CASCADE;
"

# Temporarily disable foreign key constraints for faster import
echo "🔓 Temporarily disabling foreign key constraints..."
execute_sql "Disable foreign key constraints" "
    ALTER TABLE alternate_names DISABLE TRIGGER ALL;
"

# Import country information
if [ -f "countryInfo.txt" ]; then
    echo "📊 Importing country information..."
    grep -v '^#' countryInfo.txt | cut -f1-18 | psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
        COPY country_info (
            iso, iso3, iso_numeric, fips, country, capital, area, population,
            continent, tld, currency_code, currency_name, phone, postal_code_format,
            postal_code_regex, languages, geonameid, neighbours
        ) FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');"
    echo "✅ Country information imported"
    echo ""
fi

# Import admin1 codes
if [ -f "admin1CodesASCII.txt" ]; then
    echo "📊 Importing admin1 codes..."
    psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
        COPY admin1_codes (code, name, name_ascii, geonameid)
        FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');" < admin1CodesASCII.txt
    echo "✅ Admin1 codes imported"
    echo ""
fi

# Import admin2 codes
if [ -f "admin2Codes.txt" ]; then
    echo "📊 Importing admin2 codes..."
    psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
        COPY admin2_codes (code, name, name_ascii, geonameid)
        FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');" < admin2Codes.txt
    echo "✅ Admin2 codes imported"
    echo ""
fi

# Import language codes
if [ -f "iso-languagecodes.txt" ]; then
    echo "📊 Importing language codes..."
    tail -n +2 iso-languagecodes.txt | psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
        COPY language_codes (iso_639_3, iso_639_2, iso_639_1, language_name)
        FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');"
    echo "✅ Language codes imported"
    echo ""
fi

# Import timezone data
if [ -f "timeZones.txt" ]; then
    echo "📊 Importing timezone data..."
    tail -n +2 timeZones.txt | psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
        COPY timezones (country_code, timezone_id, gmt_offset, dst_offset, raw_offset)
        FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');"
    echo "✅ Timezone data imported"
    echo ""
fi

# Import main geonames data (test with small dataset first)
if [ -f "allCountries_test.txt" ]; then
    echo "📊 Importing test geonames data..."
    psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
        COPY geonames (
            geonameid, name, asciiname, alternatenames, latitude, longitude,
            feature_class, feature_code, country_code, cc2, admin1_code,
            admin2_code, admin3_code, admin4_code, population, elevation,
            dem, timezone, modification_date
        ) FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');" < allCountries_test.txt
    echo "✅ Test geonames data imported"
    echo ""
elif [ -f "allCountries.txt" ]; then
    echo "📊 Importing main geonames data (this may take several minutes)..."
    psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
        COPY geonames (
            geonameid, name, asciiname, alternatenames, latitude, longitude,
            feature_class, feature_code, country_code, cc2, admin1_code,
            admin2_code, admin3_code, admin4_code, population, elevation,
            dem, timezone, modification_date
        ) FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');" < allCountries.txt
    echo "✅ Main geonames data imported"
    echo ""
fi

# Import alternate names (only for existing geonames)
if [ -f "alternateNamesV2.txt" ]; then
    echo "📊 Importing alternate names (this may take several minutes)..."
    echo "   Processing alternate names with validation..."

    # Use a single psql session with proper input redirection
    {
        echo "CREATE TEMP TABLE temp_alternate_names (
            alternatenameid INTEGER,
            geonameid INTEGER,
            isolanguage VARCHAR(7),
            alternate_name VARCHAR(400),
            is_preferred_name BOOLEAN,
            is_short_name BOOLEAN,
            is_colloquial BOOLEAN,
            is_historic BOOLEAN,
            from_period TEXT,
            to_period TEXT
        );"

        echo "COPY temp_alternate_names (
            alternatenameid, geonameid, isolanguage, alternate_name,
            is_preferred_name, is_short_name, is_colloquial, is_historic,
            from_period, to_period
        ) FROM STDIN WITH (FORMAT text, DELIMITER E'\t', NULL '');"

        cat alternateNamesV2.txt

        echo "\\."

        echo "INSERT INTO alternate_names (
            alternatenameid, geonameid, isolanguage, alternate_name,
            is_preferred_name, is_short_name, is_colloquial, is_historic,
            from_period, to_period
        )
        SELECT t.alternatenameid, t.geonameid, t.isolanguage, t.alternate_name,
               t.is_preferred_name, t.is_short_name, t.is_colloquial, t.is_historic,
               t.from_period, t.to_period
        FROM temp_alternate_names t
        WHERE EXISTS (SELECT 1 FROM geonames g WHERE g.geonameid = t.geonameid);"

        echo "DROP TABLE temp_alternate_names;"
    } | psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE"

    echo "✅ Alternate names imported (validated against existing geonames)"
    echo ""
fi

# Re-enable foreign key constraints
echo "🔒 Re-enabling foreign key constraints..."
execute_sql "Enable foreign key constraints" "
    ALTER TABLE alternate_names ENABLE TRIGGER ALL;
"

# Reset PostgreSQL settings to normal operation
echo "⚙️  Resetting database to normal operation..."
execute_sql "Reset database settings" "
    SET synchronous_commit = on;
    SET commit_delay = 0;
"

# Update statistics for query optimization
echo "📈 Updating database statistics..."
execute_sql "Analyzing tables" "ANALYZE;"

# Show import summary
echo "📋 Import Summary:"
echo "=================="
psql -h "$PGHOST" -U "$PGUSER" -d "$PGDATABASE" -c "
    SELECT
        'geonames' as table_name,
        count(*) as records
    FROM geonames
    UNION ALL
    SELECT
        'alternate_names' as table_name,
        count(*) as records
    FROM alternate_names
    UNION ALL
    SELECT
        'country_info' as table_name,
        count(*) as records
    FROM country_info
    UNION ALL
    SELECT
        'admin1_codes' as table_name,
        count(*) as records
    FROM admin1_codes
    UNION ALL
    SELECT
        'admin2_codes' as table_name,
        count(*) as records
    FROM admin2_codes;
"

echo ""
echo "🎉 GeoNames data import completed successfully!"
echo ""
echo "💡 Tips:"
echo "  - Use the 'geonames_qgis' view for QGIS integration"
echo "  - All coordinates are in WGS84 (EPSG:4326) format"
echo "  - Check the README.md for query examples"