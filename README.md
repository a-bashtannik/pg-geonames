# PostgreSQL GeoNames Database

A Docker-based PostgreSQL setup for GeoNames geographical data with automatic download and import capabilities.

## Description

This project provides a complete solution for working with [GeoNames.org](https://www.geonames.org/) geographical data in PostgreSQL with PostGIS. Features include:

- **PostgreSQL + PostGIS** setup for geographical data
- **Automated download** of latest GeoNames data files
- **Complete schema** matching original GeoNames structure
- **Settlements view** optimized for populated places with QGIS support
- **Read-optimized indexes** for fast querying
- **UTF-8 support** for international place names

**Data Sources:**
- [GeoNames.org](https://www.geonames.org/) - Free geographical database
- [GeoNames Export Documentation](https://download.geonames.org/export/dump/readme.txt)
- [GeoNames Feature Codes](https://www.geonames.org/export/codes.html)

**Database Schema:**
- Core tables: `geonames`, `alternate_names`, `country_info`, `admin1_codes`, `admin2_codes`
- Reference tables: `language_codes`, `timezones`
- Views: `geonames_qgis`, `settlements` (optimized for populated places)

## First Launch

1. **Setup environment**:
```bash
cp .env.example .env
# Edit .env with your database credentials
```

2. **Start database**:
```bash
docker-compose up -d postgres
```

3. **Download GeoNames data** (~2GB):
```bash
docker-compose --profile download up
```

4. **Import data** (10-30 minutes):
```bash
docker-compose --profile import up
```
   *Note: PostgreSQL is optimized for bulk imports with increased WAL size, extended checkpoint intervals, and disabled foreign key validation during import.*

5. **Verify installation**:
```bash
docker exec pg-geonames psql -U geonames_user -d geonames_db -c "SELECT COUNT(*) FROM settlements;"
```

## Update

To update with latest GeoNames data:

```bash
# Download fresh data
docker-compose --profile download up

# Re-import (truncates existing data)
docker-compose --profile import up
```

## How to rebuild everything

If you need to completely rebuild the database from scratch:

```bash
# 1. Stop all services and remove all data
docker-compose down -v

# 2. Remove any cached images (optional)
docker-compose pull

# 3. Start fresh database
docker-compose up -d postgres

# 4. Download latest GeoNames data
docker-compose --profile download up

# 5. Import fresh data
docker-compose --profile import up

# 6. Verify the rebuild
docker exec pg-geonames psql -U geonames_user -d geonames_db -c "SELECT COUNT(*) FROM settlements;"
```

**If step 4 or 5 fails with networking errors**, clean up orphaned containers first:
```bash
# Clean up any orphaned containers
docker rm -f geonames-downloader geonames-importer 2>/dev/null || true

# Then retry the failed step
docker-compose --profile download up    # For step 4
docker-compose --profile import up      # For step 5
```

This process:
- Removes all PostgreSQL data volumes (`-v` flag)
- Downloads the latest GeoNames data files
- Recreates all database tables and indexes
- Imports fresh data with optimized performance settings
- Validates the installation

## QGIS Access

### Database Connection
- **Host**: localhost
- **Port**: 5432 (or your configured port)
- **Database**: geonames_db
- **Username**: geonames_user
- **Password**: your_configured_password

### Recommended Layers
1. **Settlements**: Use `settlements` view for populated places
   - **Geometry column**: `geometry`
   - **SRID**: 4326 (WGS84)
   - **Features**: Cities, towns, villages with population data

2. **All Points**: Use `geonames_qgis` view for all geographical features
   - **Geometry column**: `geometry`
   - **SRID**: 4326 (WGS84)

### Example Queries in QGIS
```sql
-- Cities with population > 100,000
SELECT * FROM settlements WHERE settlement_type = 'City'

-- Villages in specific country
SELECT * FROM settlements WHERE settlement_type = 'Village' AND country_code = 'US'

-- All features in bounding box
SELECT * FROM geonames_qgis WHERE ST_Within(geometry, ST_MakeEnvelope(-1, 40, 3, 44, 4326))
```

## Maintenance and Debug

```bash
# Check service status
docker-compose ps

# View database logs
docker logs pg-geonames

# Connect to database
docker exec -it pg-geonames psql -U geonames_user -d geonames_db

# Check data statistics
docker exec pg-geonames psql -U geonames_user -d geonames_db -c "
SELECT
  'geonames' as table_name, COUNT(*) as records FROM geonames
UNION ALL
SELECT 'settlements' as table_name, COUNT(*) as records FROM settlements
UNION ALL
SELECT 'countries' as table_name, COUNT(*) as records FROM country_info;"

# Check disk usage
docker exec pg-geonames psql -U geonames_user -d geonames_db -c "
SELECT
  schemaname,
  tablename,
  pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;"

# Rebuild database from scratch
docker-compose down -v && docker-compose up -d postgres

# Force reimport with fresh data
docker-compose --profile download up && docker-compose --profile import up

# Backup database
docker exec pg-geonames pg_dump -U geonames_user geonames_db > geonames_backup.sql

# Restore database
docker exec -i pg-geonames psql -U geonames_user -d geonames_db < geonames_backup.sql

# Performance tuning check
docker exec pg-geonames psql -U geonames_user -d geonames_db -c "
SELECT schemaname, tablename, indexname, num_scans, tuples_read, tuples_fetched
FROM pg_stat_user_indexes
ORDER BY num_scans DESC;"
```

**Environment Configuration (`.env`):**
```bash
POSTGRES_DB=geonames_db
POSTGRES_USER=geonames_user
POSTGRES_PASSWORD=your_secure_password
DB_PORT=5432
```

## Known Issues and Troubleshooting

### Docker Container Cleanup Issues

**Issue**: `docker-compose --profile download up` or `--profile import up` fails with networking errors.

**Root Cause**: Orphaned containers from previous runs interfering with networking.

**Solution**: Clean up orphaned containers before running profiles:
```bash
# Remove any existing downloader/importer containers
docker rm -f geonames-downloader geonames-importer 2>/dev/null || true

# Then run the profile commands normally
docker-compose --profile download up
docker-compose --profile import up
```

**Data License:** [Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/)