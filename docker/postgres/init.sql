-- GeoNames Database Schema
-- Based on GeoNames.org data structure
-- Documentation: https://download.geonames.org/export/dump/readme.txt

-- Enable PostGIS extension
CREATE EXTENSION IF NOT EXISTS postgis;

-- Main geonames table - core geographical data
CREATE TABLE IF NOT EXISTS geonames (
    geonameid INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    asciiname TEXT,
    alternatenames TEXT,
    latitude NUMERIC(10,8),
    longitude NUMERIC(11,8),
    feature_class CHAR(1), -- A: country/state, H: stream/lake, L: parks/area, P: city/village, R: roads/railroad, S: spot/building/farm, T: mountain/hill/rock, U: undersea, V: forest/heath
    feature_code VARCHAR(10),
    country_code CHAR(2),
    cc2 VARCHAR(200), -- alternate country codes
    admin1_code VARCHAR(20), -- fipscode (subject to change to iso code)
    admin2_code VARCHAR(80), -- code for the second administrative division
    admin3_code VARCHAR(20), -- code for third level administrative division
    admin4_code VARCHAR(20), -- code for fourth level administrative division
    population BIGINT,
    elevation INTEGER, -- in meters
    dem INTEGER, -- digital elevation model, srtm3 or gtopo30
    timezone VARCHAR(40),
    modification_date DATE
);

-- Alternate names table
CREATE TABLE IF NOT EXISTS alternate_names (
    alternatenameid INTEGER PRIMARY KEY,
    geonameid INTEGER NOT NULL,
    isolanguage VARCHAR(7), -- iso 639 language code 2- or 3-characters, optionally followed by a hyphen and a countrycode
    alternate_name VARCHAR(400),
    is_preferred_name BOOLEAN DEFAULT FALSE,
    is_short_name BOOLEAN DEFAULT FALSE,
    is_colloquial BOOLEAN DEFAULT FALSE,
    is_historic BOOLEAN DEFAULT FALSE,
    from_period TEXT, -- from period when the name was used
    to_period TEXT, -- to period when the name was used
    FOREIGN KEY (geonameid) REFERENCES geonames(geonameid)
);

-- Country information
CREATE TABLE IF NOT EXISTS country_info (
    iso CHAR(2) PRIMARY KEY,
    iso3 CHAR(3),
    iso_numeric INTEGER,
    fips CHAR(2),
    country VARCHAR(200),
    capital VARCHAR(200),
    area NUMERIC(10,2), -- in square km
    population BIGINT,
    continent CHAR(2), -- AF: Africa, AS: Asia, EU: Europe, NA: North America, OC: Oceania, SA: South America, AN: Antarctica
    tld VARCHAR(10), -- top level domain
    currency_code CHAR(3),
    currency_name VARCHAR(50),
    phone VARCHAR(20),
    postal_code_format VARCHAR(100),
    postal_code_regex VARCHAR(200),
    languages VARCHAR(200),
    geonameid INTEGER,
    neighbours VARCHAR(200) -- country codes separated by comma
);

-- Administrative division codes (level 1) - states, provinces
CREATE TABLE IF NOT EXISTS admin1_codes (
    code VARCHAR(50) PRIMARY KEY, -- concatenation of country code and admin1 code
    name VARCHAR(200),
    name_ascii VARCHAR(200),
    geonameid INTEGER
);

-- Administrative division codes (level 2) - counties, districts
CREATE TABLE IF NOT EXISTS admin2_codes (
    code VARCHAR(100) PRIMARY KEY, -- concatenation of country code, admin1 code and admin2 code
    name VARCHAR(200),
    name_ascii VARCHAR(200),
    geonameid INTEGER
);

-- Language codes reference
CREATE TABLE IF NOT EXISTS language_codes (
    iso_639_3 VARCHAR(10),
    iso_639_2 VARCHAR(20),
    iso_639_1 VARCHAR(10),
    language_name VARCHAR(200)
);

-- Timezone information
CREATE TABLE IF NOT EXISTS timezones (
    timezone_id VARCHAR(40) PRIMARY KEY,
    country_code CHAR(2),
    gmt_offset NUMERIC(3,1),
    dst_offset NUMERIC(3,1),
    raw_offset NUMERIC(3,1)
);

-- Indexes for better performance
CREATE INDEX IF NOT EXISTS idx_geonames_country ON geonames(country_code);
CREATE INDEX IF NOT EXISTS idx_geonames_feature ON geonames(feature_class, feature_code);
CREATE INDEX IF NOT EXISTS idx_geonames_coords ON geonames(latitude, longitude);
CREATE INDEX IF NOT EXISTS idx_geonames_name ON geonames(name);
CREATE INDEX IF NOT EXISTS idx_geonames_population ON geonames(population);
CREATE INDEX IF NOT EXISTS idx_alternate_names_geonameid ON alternate_names(geonameid);
CREATE INDEX IF NOT EXISTS idx_alternate_names_language ON alternate_names(isolanguage);

-- Additional indexes optimized for settlements view (read-only workload)
CREATE INDEX IF NOT EXISTS idx_geonames_settlements ON geonames(feature_class, population DESC, country_code) WHERE feature_class = 'P';
CREATE INDEX IF NOT EXISTS idx_geonames_populated_places ON geonames(feature_class, feature_code, population DESC) WHERE feature_class = 'P' AND population > 0;
-- Note: Cannot use subquery in index predicate, so creating a broader index for alternate names
CREATE INDEX IF NOT EXISTS idx_alternate_names_settlements ON alternate_names(geonameid, alternate_name);

-- Create a view for QGIS-friendly coordinate format
CREATE OR REPLACE VIEW geonames_qgis AS
SELECT
    geonameid,
    name,
    asciiname,
    alternatenames,
    ST_SetSRID(ST_MakePoint(longitude, latitude), 4326) AS geometry, -- WGS84
    feature_class,
    feature_code,
    country_code,
    admin1_code,
    admin2_code,
    population,
    elevation,
    timezone,
    modification_date
FROM geonames
WHERE latitude IS NOT NULL AND longitude IS NOT NULL;

-- Create settlements view for populated places
CREATE OR REPLACE VIEW settlements AS
SELECT
    g.geonameid AS settlement_id,
    g.name AS settlement_name,
    COALESCE(
        string_agg(
            DISTINCT an.alternate_name,
            ', '
            ORDER BY an.alternate_name
        ),
        ''
    ) AS alternative_names,
    g.population,
    g.feature_code AS original_code,
    CASE
        WHEN g.feature_code = 'PPL' THEN 'PPL - populated place (city, town, village)'
        WHEN g.feature_code = 'PPLA' THEN 'PPLA - seat of first-order administrative division'
        WHEN g.feature_code = 'PPLA2' THEN 'PPLA2 - seat of second-order administrative division'
        WHEN g.feature_code = 'PPLA3' THEN 'PPLA3 - seat of third-order administrative division'
        WHEN g.feature_code = 'PPLA4' THEN 'PPLA4 - seat of fourth-order administrative division'
        WHEN g.feature_code = 'PPLA5' THEN 'PPLA5 - seat of fifth-order administrative division'
        WHEN g.feature_code = 'PPLC' THEN 'PPLC - capital of political entity'
        WHEN g.feature_code = 'PPLCH' THEN 'PPLCH - historical capital of political entity'
        WHEN g.feature_code = 'PPLF' THEN 'PPLF - farm village'
        WHEN g.feature_code = 'PPLG' THEN 'PPLG - seat of government of political entity'
        WHEN g.feature_code = 'PPLH' THEN 'PPLH - historical populated place'
        WHEN g.feature_code = 'PPLL' THEN 'PPLL - populated locality'
        WHEN g.feature_code = 'PPLQ' THEN 'PPLQ - abandoned populated place'
        WHEN g.feature_code = 'PPLR' THEN 'PPLR - religious populated place'
        WHEN g.feature_code = 'PPLS' THEN 'PPLS - populated places'
        WHEN g.feature_code = 'PPLW' THEN 'PPLW - destroyed populated place'
        WHEN g.feature_code = 'PPLX' THEN 'PPLX - section of populated place'
        ELSE g.feature_code || ' - populated place'
    END AS feature_description,
    CASE
        WHEN g.feature_code IN ('PPLC', 'PPLG') THEN 'Capital'
        WHEN g.feature_code IN ('PPLA', 'PPLA2', 'PPLA3', 'PPLA4', 'PPLA5') THEN 'Administrative Center'
        WHEN g.feature_code = 'PPL' AND g.population >= 100000 THEN 'City'
        WHEN g.feature_code = 'PPL' AND g.population >= 10000 THEN 'Town'
        WHEN g.feature_code = 'PPL' AND g.population > 0 THEN 'Village'
        WHEN g.feature_code = 'PPL' THEN 'Settlement'
        WHEN g.feature_code = 'PPLF' THEN 'Farm Village'
        WHEN g.feature_code = 'PPLL' THEN 'Locality'
        WHEN g.feature_code = 'PPLR' THEN 'Religious Settlement'
        WHEN g.feature_code = 'PPLH' THEN 'Historical Settlement'
        WHEN g.feature_code = 'PPLQ' THEN 'Abandoned Settlement'
        WHEN g.feature_code = 'PPLW' THEN 'Destroyed Settlement'
        WHEN g.feature_code = 'PPLX' THEN 'Settlement Section'
        WHEN g.feature_code = 'PPLS' THEN 'Multiple Settlements'
        ELSE 'Settlement'
    END AS settlement_type,
    g.country_code,
    g.admin1_code,
    g.admin2_code,
    ST_SetSRID(ST_MakePoint(g.longitude, g.latitude), 4326) AS geometry,
    g.latitude,
    g.longitude,
    g.timezone,
    g.modification_date
FROM geonames g
LEFT JOIN alternate_names an ON g.geonameid = an.geonameid
WHERE g.feature_class = 'P'
  AND g.latitude IS NOT NULL
  AND g.longitude IS NOT NULL
GROUP BY
    g.geonameid,
    g.name,
    g.population,
    g.feature_code,
    g.country_code,
    g.admin1_code,
    g.admin2_code,
    g.latitude,
    g.longitude,
    g.timezone,
    g.modification_date;