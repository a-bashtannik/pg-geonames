-- GeoNames Database Schema
-- Based on GeoNames.org data structure
-- Documentation: https://download.geonames.org/export/dump/readme.txt

-- Enable PostGIS extension
CREATE EXTENSION IF NOT EXISTS postgis;

-- Main geonames table - core geographical data
CREATE TABLE IF NOT EXISTS geonames (
    geonameid INTEGER PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    asciiname VARCHAR(200),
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