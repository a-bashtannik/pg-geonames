# PostgreSQL GeoNames Database

A Docker-based PostgreSQL setup for GeoNames geographical data with automatic download and import capabilities.

## Overview

This project provides a complete solution for working with GeoNames.org data in PostgreSQL:
- **Download**: Fetches latest GeoNames data files automatically
- **Schema**: PostgreSQL tables matching original GeoNames structure
- **Import**: Bulk data import with proper indexing
- **QGIS Support**: Geometry view for GIS applications

## Quick Start

1. **Setup environment**:
```bash
cp .env.example .env
# Edit .env with your database credentials
```

2. **Start PostgreSQL**:
```bash
docker-compose up -d postgres
```

3. **Download GeoNames data**:
```bash
docker-compose --profile download up
```

4. **Import data into database**:
```bash
docker-compose --profile import up
```

## Database Schema

The database contains these main tables:

### Core Tables
- **`geonames`** - Main geographical points (cities, mountains, etc.)
- **`alternate_names`** - Alternative names in different languages
- **`country_info`** - Country details (area, population, currency, etc.)
- **`admin1_codes`** - Administrative divisions level 1 (states/provinces)
- **`admin2_codes`** - Administrative divisions level 2 (counties/districts)

### Reference Tables
- **`language_codes`** - ISO language code lookup
- **`timezones`** - Timezone information with offsets

### QGIS Integration
- **`geonames_qgis`** - View with PostGIS geometry for QGIS

## Data Structure

### GeoNames Table Fields
| Field | Type | Description |
|-------|------|-------------|
| geonameid | INTEGER | Unique identifier |
| name | VARCHAR(200) | Main place name |
| asciiname | VARCHAR(200) | ASCII version of name |
| alternatenames | TEXT | Comma-separated alternate names |
| latitude | NUMERIC(10,8) | Latitude in WGS84 |
| longitude | NUMERIC(11,8) | Longitude in WGS84 |
| feature_class | CHAR(1) | A=country/state, H=stream/lake, L=parks, P=city, R=roads, S=buildings, T=mountains, U=undersea, V=forest |
| feature_code | VARCHAR(10) | Detailed feature classification |
| country_code | CHAR(2) | ISO 3166-1 alpha-2 country code |
| admin1_code | VARCHAR(20) | Administrative division level 1 |
| admin2_code | VARCHAR(80) | Administrative division level 2 |
| population | BIGINT | Population count |
| elevation | INTEGER | Elevation in meters |
| timezone | VARCHAR(40) | IANA timezone identifier |

## Container Management

### Start database only
```bash
docker-compose up -d postgres
```

### Download GeoNames data
```bash
docker-compose --profile download up
```

### Import data into database
```bash
docker-compose --profile import up
```

### Stop all services
```bash
docker-compose down
```

### Clean slate (removes all data)
```bash
docker-compose down -v
```

## Database Access

### Connect from host
```bash
psql -h localhost -p 5432 -U geonames_user -d geonames_db
```

### Connect via Docker
```bash
docker exec -it pg-geonames psql -U geonames_user -d geonames_db
```

## Example Queries

### Find cities with population > 1 million
```sql
SELECT name, country_code, population, latitude, longitude
FROM geonames
WHERE feature_class = 'P'
  AND feature_code IN ('PPL', 'PPLC')
  AND population > 1000000
ORDER BY population DESC;
```

### Get all names for a place
```sql
SELECT g.name as main_name, an.alternate_name, an.isolanguage
FROM geonames g
JOIN alternate_names an ON g.geonameid = an.geonameid
WHERE g.name = 'Paris' AND g.country_code = 'FR';
```

### Find places near coordinates
```sql
SELECT name, country_code, latitude, longitude,
       ABS(latitude - 48.8566) + ABS(longitude - 2.3522) as distance
FROM geonames
WHERE ABS(latitude - 48.8566) < 0.1
  AND ABS(longitude - 2.3522) < 0.1
ORDER BY distance
LIMIT 10;
```

### Country statistics
```sql
SELECT ci.country, ci.population as country_pop,
       COUNT(g.geonameid) as places_count
FROM country_info ci
LEFT JOIN geonames g ON ci.iso = g.country_code
GROUP BY ci.country, ci.population
ORDER BY ci.population DESC;
```

## QGIS Integration

Use the `geonames_qgis` view for QGIS:

1. **Add PostGIS connection** in QGIS with your database credentials
2. **Add layer** from the `geonames_qgis` view
3. **Geometry column**: `geometry` (POINT, EPSG:4326)

The view includes proper WGS84 point geometries for direct mapping.

## Data Files

Downloaded files (stored in `storage/geonames/`):
- `allCountries.txt` - All geographical features (~1.7GB)
- `alternateNamesV2.txt` - Alternative names (~760MB)
- `countryInfo.txt` - Country information
- `admin1CodesASCII.txt` - State/province codes
- `admin2Codes.txt` - County/district codes
- `iso-languagecodes.txt` - Language reference
- `timeZones.txt` - Timezone data

## Performance Notes

- **Import time**: 10-30 minutes depending on system
- **Storage**: ~3-4GB for full dataset
- **Indexes**: Created automatically for common queries
- **Memory**: Recommend 4GB+ RAM for smooth operation

## Configuration

Environment variables (`.env`):
```bash
POSTGRES_DB=geonames_db
POSTGRES_USER=geonames_user
POSTGRES_PASSWORD=your_secure_password
DB_PORT=5432
```

## License

GeoNames data is licensed under Creative Commons Attribution 4.0.
Database schema and scripts are provided as-is for educational/research use.