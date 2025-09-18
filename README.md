# PostgreSQL Geonames Database

A Docker-based PostgreSQL setup for geonames data with automatic initialization.

## Setup

1. Copy environment variables:
```bash
cp .env.example .env
```

2. Edit `.env` file with your preferred database credentials.

## Container Management

### Start the database
```bash
docker-compose up -d
```

### Stop the database
```bash
docker-compose down
```

### Rebuild and start (recreates database)
```bash
docker-compose down -v
docker-compose up -d --build
```

### View logs
```bash
docker-compose logs -f postgres
```

### Check container status
```bash
docker-compose ps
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

## Configuration

- **Database**: geonames_db
- **User**: geonames_user
- **Port**: 5432 (configurable via .env)
- **Initialization**: `docker/postgres/init.sql` runs on first start
- **Data persistence**: PostgreSQL data is stored in `postgres_data` volume

The database automatically initializes with sample tables and data on first run.

## Geonames Data Download

### Download geonames data (optional)
```bash
docker-compose --profile download up
```

This will:
- Run an Alpine Linux container with `wget` and `unzip`
- Download all countries data (`allCountries.zip`)
- Download alternative names (`alternateNamesV2.zip`)
- Download supporting files (country info, feature codes, etc.)
- Extract all files to the `storage/geonames/` directory
- Files are stored outside the container and persist between runs

### Check downloaded data
```bash
ls -la storage/geonames/
```

### Clean up after download
```bash
docker-compose --profile download down
```

**Note**: The `storage/` directory is excluded from git. Downloaded files can be several GB in size.