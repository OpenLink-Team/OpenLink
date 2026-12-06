-- ============================================================
-- AI-ABPS
-- Migration 014: Geospatial / PostGIS
-- Based on ABPS ERD v9
--
-- 30 ERD tables:
--   1.  spatial_ref_sys              <-- PostGIS-managed
--   2.  geo_datasets
--   3.  spatial_layers
--   4.  geo_import_staging
--   5.  geo_validation_results
--   6.  network_topology_versions
--   7.  rail_network_nodes
--   8.  rail_network_edges
--   9.  edge_restrictions
--   10. km_posts
--   11. station_capacity
--   12. station_tracks
--   13. junction_edges
--   14. junction_route_conflicts
--   15. signal_edges
--   16. depots_yards
--   17. geo_hazard_zones
--   18. planned_block_footprints
--   19. maintenance_job_locations
--   20. safety_isolation_zones
--   21. job_isolation_checks
--   22. train_positions
--   23. edge_occupancy
--   24. movement_routes
--   25. movement_route_edges
--   26. conflict_locations
--   27. conflict_hazards
--   28. simulation_topology_versions
--   29. spatial_feature_definitions
--   30. spatial_feature_values
--
-- IMPORTANT:
-- spatial_ref_sys is created and managed by PostGIS.
-- DO NOT CREATE spatial_ref_sys manually.
-- ============================================================


-- ============================================================
-- 0. EXTENSIONS
-- ============================================================

CREATE EXTENSION IF NOT EXISTS postgis;

CREATE EXTENSION IF NOT EXISTS btree_gist;


-- ============================================================
-- 1. spatial_ref_sys
-- ============================================================
-- DO NOT CREATE THIS TABLE.
--
-- It is created by:
--
-- CREATE EXTENSION postgis;
--
-- ABPS only references:
--   spatial_ref_sys.srid
--
-- Default CRS:
--   EPSG:4326  -> geometry storage
--   EPSG:7755  -> India metric calculations
-- ============================================================


-- ============================================================
-- 2. geo_datasets
-- ============================================================

CREATE TABLE IF NOT EXISTS geo_datasets (
    dataset_id              BIGINT GENERATED ALWAYS AS IDENTITY,
    source_id               BIGINT,
    supplied_by             BIGINT,
    supersedes_dataset_id   BIGINT,

    dataset_code            VARCHAR(100) NOT NULL,
    dataset_name            VARCHAR(255) NOT NULL,
    supplier_name           VARCHAR(255),
    source_version          VARCHAR(100),

    collected_on            DATE,
    received_at             TIMESTAMPTZ,

    accuracy_m              NUMERIC(12,3),

    capture_method          VARCHAR(30) NOT NULL,

    license_ref             VARCHAR(500),

    status                  VARCHAR(20) NOT NULL DEFAULT 'PENDING',

    CONSTRAINT pk_geo_datasets
        PRIMARY KEY (dataset_id),

    CONSTRAINT fk_geo_datasets_source
        FOREIGN KEY (source_id)
        REFERENCES data_sources(source_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_geo_datasets_supplier
        FOREIGN KEY (supplied_by)
        REFERENCES users(user_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_geo_datasets_supersedes
        FOREIGN KEY (supersedes_dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT uq_geo_datasets_code_version
        UNIQUE (dataset_code, source_version),

    CONSTRAINT chk_geo_datasets_capture_method
        CHECK (
            capture_method IN (
                'GPS_SURVEY',
                'TOTAL_STATION',
                'LIDAR',
                'DIGITIZED',
                'DERIVED',
                'EXTERNAL_FEED',
                'MANUAL'
            )
        ),

    CONSTRAINT chk_geo_datasets_accuracy
        CHECK (accuracy_m IS NULL OR accuracy_m >= 0),

    CONSTRAINT chk_geo_datasets_status
        CHECK (
            status IN (
                'PENDING',
                'VALIDATED',
                'ACCEPTED',
                'REJECTED',
                'SUPERSEDED'
            )
        )
);


CREATE INDEX IF NOT EXISTS idx_geo_datasets_source
    ON geo_datasets(source_id);

CREATE INDEX IF NOT EXISTS idx_geo_datasets_status
    ON geo_datasets(status);


-- ============================================================
-- 3. spatial_layers
-- ============================================================

CREATE TABLE IF NOT EXISTS spatial_layers (
    layer_id            BIGINT GENERATED ALWAYS AS IDENTITY,

    entity_type_id      BIGINT,
    dataset_id          BIGINT,

    srid                INTEGER NOT NULL DEFAULT 4326,
    metric_srid         INTEGER NOT NULL DEFAULT 7755,

    layer_code          VARCHAR(100) NOT NULL,
    layer_name          VARCHAR(255) NOT NULL,

    table_name          VARCHAR(255) NOT NULL,
    geometry_column     VARCHAR(255) NOT NULL,

    geometry_type       VARCHAR(30) NOT NULL,

    layer_group         VARCHAR(20) NOT NULL,
    source_version      VARCHAR(100),

    visibility          VARCHAR(20) NOT NULL DEFAULT 'INTERNAL',

    min_zoom            NUMERIC(6,2),
    max_zoom            NUMERIC(6,2),

    style_ref           VARCHAR(255),

    is_active           BOOLEAN NOT NULL DEFAULT TRUE,

    updated_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_spatial_layers
        PRIMARY KEY (layer_id),

    CONSTRAINT fk_spatial_layers_entity_type
        FOREIGN KEY (entity_type_id)
        REFERENCES entity_types(entity_type_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_spatial_layers_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

	CONSTRAINT fk_spatial_layers_srid
    FOREIGN KEY (srid)
    REFERENCES spatial_srid_registry(srid)
    ON DELETE RESTRICT,

	CONSTRAINT fk_spatial_layers_metric_srid
    FOREIGN KEY (metric_srid)
    REFERENCES spatial_srid_registry(srid)
    ON DELETE RESTRICT,

    CONSTRAINT uq_spatial_layers_code
        UNIQUE (layer_code),

    CONSTRAINT uq_spatial_layers_table_geometry
        UNIQUE (table_name, geometry_column),

    CONSTRAINT chk_spatial_layers_geometry_type
        CHECK (
            geometry_type IN (
                'POINT',
                'LINESTRING',
                'POLYGON',
                'MULTIPOINT',
                'MULTILINESTRING',
                'MULTIPOLYGON',
                'GEOMETRY'
            )
        ),

    CONSTRAINT chk_spatial_layers_group
        CHECK (layer_group IN ('STATIC', 'DYNAMIC')),

    CONSTRAINT chk_spatial_layers_visibility
        CHECK (
            visibility IN (
                'PUBLIC',
                'INTERNAL',
                'HIDDEN'
            )
        ),

    CONSTRAINT chk_spatial_layers_zoom
        CHECK (
            min_zoom IS NULL
            OR max_zoom IS NULL
            OR min_zoom <= max_zoom
        )
);
SELECT current_user;
SELECT
    schemaname,
    tablename,
    tableowner
FROM pg_tables
WHERE tablename = 'spatial_ref_sys';
GRANT REFERENCES (srid)
ON TABLE public.spatial_ref_sys
TO PUBLIC;
SELECT current_user, current_database();
SELECT
    schemaname,
    tablename,
    tableowner
FROM pg_tables
WHERE tablename = 'spatial_ref_sys';
GRANT REFERENCES (srid)
ON TABLE public.spatial_ref_sys
TO neondb_owner;
CREATE INDEX IF NOT EXISTS idx_spatial_layers_dataset
    ON spatial_layers(dataset_id);

CREATE INDEX IF NOT EXISTS idx_spatial_layers_entity_type
    ON spatial_layers(entity_type_id);


SELECT
    current_user,
    pg_has_role(current_user, 'cloud_admin', 'MEMBER')
        AS is_cloud_admin_member;

SELECT
    current_user,
    pg_has_role(current_user, 'cloud_admin', 'MEMBER')
        AS is_cloud_admin_member;

SELECT
    has_table_privilege(
        current_user,
        'public.spatial_ref_sys',
        'REFERENCES'
    ) AS has_references_permission;

SET ROLE cloud_admin;

GRANT REFERENCES (srid)
ON TABLE public.spatial_ref_sys
TO neondb_owner;

RESET ROLE;

SELECT has_table_privilege(
    'neondb_owner',
    'public.spatial_ref_sys',
    'REFERENCES'
);


SELECT
    current_user,
    has_table_privilege(
        current_user,
        'public.spatial_ref_sys',
        'REFERENCES'
    ) AS has_references_permission;


CREATE TABLE IF NOT EXISTS spatial_srid_registry (
    srid INTEGER PRIMARY KEY,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    description VARCHAR(255)
);	
SELECT srid, auth_name, auth_srid
FROM public.spatial_ref_sys
WHERE srid IN (4326, 7755);
INSERT INTO spatial_srid_registry
    (srid, description)
SELECT
    srid,
    CASE
        WHEN srid = 4326 THEN 'WGS 84 - Geographic coordinates'
        WHEN srid = 7755 THEN 'Metric coordinate reference system'
    END
FROM public.spatial_ref_sys
WHERE srid IN (4326, 7755)
ON CONFLICT (srid) DO NOTHING;

-- ============================================================
-- 4. geo_import_staging
-- ============================================================

CREATE SCHEMA IF NOT EXISTS gis_staging;


CREATE TABLE IF NOT EXISTS gis_staging.geo_import_staging (
    staging_id          BIGINT GENERATED ALWAYS AS IDENTITY,

    batch_id            BIGINT NOT NULL,
    dataset_id          BIGINT NOT NULL,
    layer_id            BIGINT NOT NULL,

    source_format       VARCHAR(20) NOT NULL,
    source_row_ref      VARCHAR(255),

    declared_srid       INTEGER,

    raw_wkt             TEXT,

    raw_properties      JSONB,

    transformed_geom    geometry(Geometry, 4326),

    staging_status      VARCHAR(20) NOT NULL DEFAULT 'RAW',

    target_table        VARCHAR(255),
    target_pk           BIGINT,

    promoted_at         TIMESTAMPTZ,

    CONSTRAINT pk_geo_import_staging
        PRIMARY KEY (staging_id),

    CONSTRAINT fk_geo_staging_batch
        FOREIGN KEY (batch_id)
        REFERENCES import_batches(batch_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_geo_staging_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_geo_staging_layer
        FOREIGN KEY (layer_id)
        REFERENCES spatial_layers(layer_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_geo_staging_format
        CHECK (
            source_format IN (
                'CSV',
                'GEOJSON',
                'SHAPEFILE',
                'API'
            )
        ),

    CONSTRAINT chk_geo_staging_status
        CHECK (
            staging_status IN (
                'RAW',
                'VALIDATING',
                'VALID',
                'INVALID',
                'TRANSFORMED',
                'PROMOTED',
                'REJECTED'
            )
        )
);


CREATE INDEX IF NOT EXISTS idx_geo_staging_batch
    ON gis_staging.geo_import_staging(batch_id);

CREATE INDEX IF NOT EXISTS idx_geo_staging_dataset
    ON gis_staging.geo_import_staging(dataset_id);

CREATE INDEX IF NOT EXISTS idx_geo_staging_status
    ON gis_staging.geo_import_staging(staging_status);

CREATE INDEX IF NOT EXISTS idx_geo_staging_geom
    ON gis_staging.geo_import_staging
    USING GIST(transformed_geom);


-- ============================================================
-- 5. geo_validation_results
-- ============================================================

CREATE TABLE IF NOT EXISTS gis_staging.geo_validation_results (
    validation_id      BIGINT GENERATED ALWAYS AS IDENTITY,

    staging_id         BIGINT NOT NULL,

    check_name         VARCHAR(50) NOT NULL,

    passed             BOOLEAN NOT NULL,

    is_hard            BOOLEAN NOT NULL DEFAULT TRUE,

    message            TEXT,

    checked_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_geo_validation_results
        PRIMARY KEY (validation_id),

    CONSTRAINT fk_geo_validation_staging
        FOREIGN KEY (staging_id)
        REFERENCES gis_staging.geo_import_staging(staging_id)
        ON DELETE CASCADE,

    CONSTRAINT chk_geo_validation_check_name
        CHECK (
            check_name IN (
                'ST_IsValid',
                'ST_IsSimple',
                'ST_IsEmpty',
                'ST_GeometryType',
                'COORD_RANGE',
                'SRID_KNOWN',
                'INSIDE_INDIA_EXTENT',
                'SNAP_TO_NETWORK'
            )
        ),

    CONSTRAINT uq_geo_validation_check
        UNIQUE (staging_id, check_name)
);


CREATE INDEX IF NOT EXISTS idx_geo_validation_staging
    ON gis_staging.geo_validation_results(staging_id);

CREATE INDEX IF NOT EXISTS idx_geo_validation_failed
    ON gis_staging.geo_validation_results(staging_id)
    WHERE passed = FALSE;


-- ============================================================
-- 6. network_topology_versions
-- ============================================================

CREATE TABLE IF NOT EXISTS network_topology_versions (
    topology_version_id     BIGINT GENERATED ALWAYS AS IDENTITY,

    parent_version_id       BIGINT,
    dataset_id              BIGINT,

    created_by              BIGINT NOT NULL,
    approved_by             BIGINT,

    version_no              INTEGER NOT NULL,
    version_label           VARCHAR(255),

    valid_from              TIMESTAMPTZ NOT NULL,
    valid_to                TIMESTAMPTZ,

    status                  VARCHAR(20) NOT NULL DEFAULT 'DRAFT',

    change_summary          TEXT,

    created_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_network_topology_versions
        PRIMARY KEY (topology_version_id),

    CONSTRAINT fk_topology_parent
        FOREIGN KEY (parent_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_topology_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_topology_created_by
        FOREIGN KEY (created_by)
        REFERENCES users(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_topology_approved_by
        FOREIGN KEY (approved_by)
        REFERENCES users(user_id)
        ON DELETE SET NULL,

    CONSTRAINT uq_topology_version_no
        UNIQUE (version_no),

    CONSTRAINT chk_topology_status
        CHECK (
            status IN (
                'DRAFT',
                'ACTIVE',
                'SUPERSEDED',
                'ARCHIVED'
            )
        ),

    CONSTRAINT chk_topology_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        ),

    CONSTRAINT ex_topology_validity
        EXCLUDE USING GIST (
            tstzrange(
                valid_from,
                valid_to,
                '[)'
            ) WITH &&
        )
        WHERE (
            status IN ('ACTIVE', 'SUPERSEDED')
        )
);


CREATE INDEX IF NOT EXISTS idx_topology_status
    ON network_topology_versions(status);

CREATE INDEX IF NOT EXISTS idx_topology_validity
    ON network_topology_versions(valid_from, valid_to);


-- ============================================================
-- 7. rail_network_nodes
-- ============================================================

CREATE TABLE IF NOT EXISTS rail_network_nodes (
    node_id                 BIGINT GENERATED ALWAYS AS IDENTITY,

    topology_version_id     BIGINT NOT NULL,

    station_id              BIGINT,
    junction_id             BIGINT,
    dataset_id              BIGINT,

    node_code               VARCHAR(100) NOT NULL,

    node_type               VARCHAR(30) NOT NULL,

    operational_status      VARCHAR(30) NOT NULL DEFAULT 'ACTIVE',

    valid_from              TIMESTAMPTZ NOT NULL,
    valid_to                TIMESTAMPTZ,

    geom                    geometry(Point, 4326) NOT NULL,

    CONSTRAINT pk_rail_network_nodes
        PRIMARY KEY (node_id),

    CONSTRAINT fk_nodes_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_nodes_station
        FOREIGN KEY (station_id)
        REFERENCES stations(station_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_nodes_junction
        FOREIGN KEY (junction_id)
        REFERENCES junctions(junction_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_nodes_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT uq_nodes_version_code
        UNIQUE (topology_version_id, node_code),

    CONSTRAINT uq_nodes_version_node
        UNIQUE (topology_version_id, node_id),

    CONSTRAINT chk_nodes_type
        CHECK (
            node_type IN (
                'STATION',
                'JUNCTION',
                'SECTION_END',
                'YARD_ENTRY'
            )
        ),

    CONSTRAINT chk_nodes_status
        CHECK (
            operational_status IN (
                'ACTIVE',
                'BLOCKED',
                'CLOSED',
                'MAINTENANCE'
            )
        ),

    CONSTRAINT chk_nodes_station_junction
        CHECK (
            num_nonnulls(station_id, junction_id) <= 1
        ),

    CONSTRAINT chk_nodes_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        ),

    CONSTRAINT chk_nodes_geom
        CHECK (
            ST_IsValid(geom)
            AND NOT ST_IsEmpty(geom)
            AND ST_SRID(geom) = 4326
        )
);


CREATE INDEX IF NOT EXISTS idx_nodes_geom
    ON rail_network_nodes USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_nodes_topology
    ON rail_network_nodes(topology_version_id);

CREATE INDEX IF NOT EXISTS idx_nodes_station
    ON rail_network_nodes(station_id);

CREATE INDEX IF NOT EXISTS idx_nodes_junction
    ON rail_network_nodes(junction_id);


-- ============================================================
-- 8. rail_network_edges
-- ============================================================

CREATE TABLE IF NOT EXISTS rail_network_edges (
    edge_id                     BIGINT GENERATED ALWAYS AS IDENTITY,

    topology_version_id         BIGINT NOT NULL,

    track_id                    BIGINT NOT NULL,
    segment_id                  BIGINT,

    from_node_id                BIGINT NOT NULL,
    to_node_id                  BIGINT NOT NULL,

    dataset_id                  BIGINT,

    edge_code                   VARCHAR(100) NOT NULL,

    permitted_direction         VARCHAR(20) NOT NULL,

    capacity_trains             INTEGER NOT NULL DEFAULT 1,
    capacity_trains_per_hour   INTEGER,

    electrification_type       VARCHAR(20) NOT NULL DEFAULT 'NONE',

    gauge                       VARCHAR(20) NOT NULL,

    operational_status          VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',

    length_m                    NUMERIC(12,3) NOT NULL,

    speed_limit_kmph            NUMERIC(8,2) NOT NULL,

    valid_from                  TIMESTAMPTZ NOT NULL,
    valid_to                    TIMESTAMPTZ,

    geom                        geometry(LineString, 4326) NOT NULL,

    CONSTRAINT pk_rail_network_edges
        PRIMARY KEY (edge_id),

    CONSTRAINT fk_edges_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_edges_track
        FOREIGN KEY (track_id)
        REFERENCES tracks(track_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_edges_segment
        FOREIGN KEY (segment_id)
        REFERENCES track_segments(segment_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_edges_from_node
        FOREIGN KEY (topology_version_id, from_node_id)
        REFERENCES rail_network_nodes(
            topology_version_id,
            node_id
        ),

    CONSTRAINT fk_edges_to_node
        FOREIGN KEY (topology_version_id, to_node_id)
        REFERENCES rail_network_nodes(
            topology_version_id,
            node_id
        ),

    CONSTRAINT fk_edges_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT uq_edges_version_code
        UNIQUE (topology_version_id, edge_code),

    CONSTRAINT chk_edges_different_nodes
        CHECK (from_node_id <> to_node_id),

    CONSTRAINT chk_edges_direction
        CHECK (
            permitted_direction IN (
                'FORWARD',
                'REVERSE',
                'BIDIRECTIONAL'
            )
        ),

    CONSTRAINT chk_edges_capacity
        CHECK (capacity_trains >= 1),

    CONSTRAINT chk_edges_capacity_hour
        CHECK (
            capacity_trains_per_hour IS NULL
            OR capacity_trains_per_hour >= 0
        ),

    CONSTRAINT chk_edges_electrification
        CHECK (
            electrification_type IN (
                'NONE',
                'AC_25KV',
                'DC_1500V',
                'DC_750V'
            )
        ),

    CONSTRAINT chk_edges_gauge
        CHECK (
            gauge IN (
                'broad',
                'standard',
                'metre',
                'narrow'
            )
        ),

    CONSTRAINT chk_edges_status
        CHECK (
            operational_status IN (
                'ACTIVE',
                'BLOCKED',
                'CLOSED',
                'MAINTENANCE'
            )
        ),

    CONSTRAINT chk_edges_measurements
        CHECK (
            length_m > 0
            AND speed_limit_kmph > 0
        ),

    CONSTRAINT chk_edges_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        ),

    CONSTRAINT chk_edges_geom
        CHECK (
            ST_IsValid(geom)
            AND ST_IsSimple(geom)
            AND NOT ST_IsEmpty(geom)
            AND ST_SRID(geom) = 4326
        )
);


CREATE INDEX IF NOT EXISTS idx_edges_geom
    ON rail_network_edges USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_edges_topology
    ON rail_network_edges(topology_version_id);

CREATE INDEX IF NOT EXISTS idx_edges_from_node
    ON rail_network_edges(from_node_id);

CREATE INDEX IF NOT EXISTS idx_edges_to_node
    ON rail_network_edges(to_node_id);

CREATE INDEX IF NOT EXISTS idx_edges_track
    ON rail_network_edges(track_id);


-- ============================================================
-- 9. edge_restrictions
-- ============================================================

CREATE TABLE IF NOT EXISTS edge_restrictions (
    restriction_id          BIGINT GENERATED ALWAYS AS IDENTITY,

    edge_id                 BIGINT NOT NULL,

    block_id                BIGINT,
    possession_id           BIGINT,
    hazard_zone_id          BIGINT,

    created_by              BIGINT,

    restriction_type       VARCHAR(30) NOT NULL,
    restricted_direction   VARCHAR(10) NOT NULL,

    speed_limit_kmph       NUMERIC(8,2),

    effective_from         TIMESTAMPTZ NOT NULL,
    effective_to           TIMESTAMPTZ,

    origin                  VARCHAR(30) NOT NULL,

    status                  VARCHAR(20) NOT NULL DEFAULT 'PROPOSED',

    reason                  TEXT,

    created_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_edge_restrictions
        PRIMARY KEY (restriction_id),

    CONSTRAINT fk_restrictions_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_restrictions_block
        FOREIGN KEY (block_id)
        REFERENCES planned_blocks(block_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_restrictions_possession
        FOREIGN KEY (possession_id)
        REFERENCES block_possessions(possession_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_restrictions_hazard
        FOREIGN KEY (hazard_zone_id)
        REFERENCES geo_hazard_zones(hazard_zone_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_restrictions_created_by
        FOREIGN KEY (created_by)
        REFERENCES users(user_id)
        ON DELETE SET NULL,

    CONSTRAINT chk_restrictions_type
        CHECK (
            restriction_type IN (
                'TEMPORARY_CLOSURE',
                'SPEED_RESTRICTION',
                'MAINTENANCE_BLOCK',
                'ROUTE_RESTRICTION'
            )
        ),

    CONSTRAINT chk_restrictions_direction
        CHECK (
            restricted_direction IN (
                'FORWARD',
                'REVERSE',
                'BOTH'
            )
        ),

    CONSTRAINT chk_restrictions_speed
        CHECK (
            restriction_type <> 'SPEED_RESTRICTION'
            OR speed_limit_kmph > 0
        ),

    CONSTRAINT chk_restrictions_validity
        CHECK (
            effective_to IS NULL
            OR effective_to > effective_from
        ),

    CONSTRAINT chk_restrictions_origin
        CHECK (
            origin IN (
                'PLANNED_BLOCK',
                'HAZARD',
                'MANUAL',
                'EXTERNAL_FEED'
            )
        ),

    CONSTRAINT chk_restrictions_status
        CHECK (
            status IN (
                'PROPOSED',
                'ACTIVE',
                'CANCELLED',
                'EXPIRED'
            )
        )
);

SELECT
    table_schema,
    table_name
FROM information_schema.tables
WHERE table_name ILIKE '%hazard%';

CREATE INDEX IF NOT EXISTS idx_edge_restrictions_time
ON edge_restrictions
USING GIST (
    edge_id,
    tstzrange(
        effective_from,
        effective_to,
        '[)'
    )
);

CREATE INDEX IF NOT EXISTS idx_edge_restrictions_edge
    ON edge_restrictions(edge_id);


-- ============================================================
-- 10. km_posts
-- ============================================================

CREATE TABLE IF NOT EXISTS km_posts (
    km_post_id              BIGINT GENERATED ALWAYS AS IDENTITY,

    section_id              BIGINT NOT NULL,
    track_id                BIGINT,

    topology_version_id     BIGINT NOT NULL,
    dataset_id              BIGINT,

    km_value                NUMERIC(10,3) NOT NULL,

    chainage_direction      VARCHAR(20) NOT NULL,

    survey_date             DATE,

    accuracy_m              NUMERIC(10,3),

    valid_from              TIMESTAMPTZ NOT NULL,
    valid_to                TIMESTAMPTZ,

    geom                    geometry(Point, 4326) NOT NULL,

    CONSTRAINT pk_km_posts
        PRIMARY KEY (km_post_id),

    CONSTRAINT fk_km_posts_section
        FOREIGN KEY (section_id)
        REFERENCES sections(section_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_km_posts_track
        FOREIGN KEY (track_id)
        REFERENCES tracks(track_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_km_posts_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_km_posts_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT uq_km_posts_location
        UNIQUE NULLS NOT DISTINCT (
            topology_version_id,
            section_id,
            track_id,
            km_value
        ),

    CONSTRAINT chk_km_posts_direction
        CHECK (
            chainage_direction IN (
                'INCREASING',
                'DECREASING'
            )
        ),

    CONSTRAINT chk_km_posts_accuracy
        CHECK (
            accuracy_m IS NULL
            OR accuracy_m >= 0
        ),

    CONSTRAINT chk_km_posts_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        )
);


CREATE INDEX IF NOT EXISTS idx_km_posts_geom
    ON km_posts USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_km_posts_track_km
    ON km_posts(track_id, km_value);


-- ============================================================
-- 11. station_capacity
-- ============================================================

CREATE TABLE IF NOT EXISTS station_capacity (
    station_capacity_id         BIGINT GENERATED ALWAYS AS IDENTITY,

    station_id                  BIGINT NOT NULL,
    topology_version_id         BIGINT NOT NULL,

    arrival_capacity_per_hour   INTEGER NOT NULL DEFAULT 0,
    departure_capacity_per_hour INTEGER NOT NULL DEFAULT 0,

    platform_count              INTEGER NOT NULL DEFAULT 0,

    operating_status            VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',

    valid_from                  TIMESTAMPTZ NOT NULL,
    valid_to                    TIMESTAMPTZ,

    CONSTRAINT pk_station_capacity
        PRIMARY KEY (station_capacity_id),

    CONSTRAINT fk_station_capacity_station
        FOREIGN KEY (station_id)
        REFERENCES stations(station_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_station_capacity_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_station_capacity
        UNIQUE (station_id, topology_version_id),

    CONSTRAINT chk_station_capacity_values
        CHECK (
            arrival_capacity_per_hour >= 0
            AND departure_capacity_per_hour >= 0
            AND platform_count >= 0
        ),

    CONSTRAINT chk_station_capacity_status
        CHECK (
            operating_status IN (
                'ACTIVE',
                'LIMITED',
                'CLOSED',
                'MAINTENANCE'
            )
        ),

    CONSTRAINT chk_station_capacity_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        )
);


-- ============================================================
-- 12. station_tracks
-- ============================================================

CREATE TABLE IF NOT EXISTS station_tracks (
    station_track_id       BIGINT GENERATED ALWAYS AS IDENTITY,

    station_id             BIGINT NOT NULL,
    track_id               BIGINT NOT NULL,

    platform_id            BIGINT,

    edge_id                BIGINT,

    topology_version_id    BIGINT NOT NULL,

    track_role             VARCHAR(30) NOT NULL,

    capacity_trains        INTEGER NOT NULL DEFAULT 1,

    usable_length_m        NUMERIC(12,3) NOT NULL,

    valid_from             TIMESTAMPTZ NOT NULL,
    valid_to               TIMESTAMPTZ,

    CONSTRAINT pk_station_tracks
        PRIMARY KEY (station_track_id),

    CONSTRAINT fk_station_tracks_station
        FOREIGN KEY (station_id)
        REFERENCES stations(station_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_station_tracks_track
        FOREIGN KEY (track_id)
        REFERENCES tracks(track_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_station_tracks_platform
        FOREIGN KEY (platform_id)
        REFERENCES station_platforms(platform_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_station_tracks_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_station_tracks_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_station_tracks
        UNIQUE (
            station_id,
            track_id,
            topology_version_id
        ),

    CONSTRAINT chk_station_tracks_role
        CHECK (
            track_role IN (
                'MAIN',
                'LOOP',
                'SIDING',
                'PLATFORM_LINE'
            )
        ),

    CONSTRAINT chk_station_tracks_capacity
        CHECK (
            capacity_trains >= 1
            AND usable_length_m > 0
        ),

    CONSTRAINT chk_station_tracks_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        )
);


-- ============================================================
-- 13. junction_edges
-- ============================================================

CREATE TABLE IF NOT EXISTS junction_edges (
    junction_edge_id       BIGINT GENERATED ALWAYS AS IDENTITY,

    junction_id            BIGINT NOT NULL,
    node_id                BIGINT NOT NULL,
    edge_id                BIGINT NOT NULL,

    edge_role              VARCHAR(20) NOT NULL,

    CONSTRAINT pk_junction_edges
        PRIMARY KEY (junction_edge_id),

    CONSTRAINT fk_junction_edges_junction
        FOREIGN KEY (junction_id)
        REFERENCES junctions(junction_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_junction_edges_node
        FOREIGN KEY (node_id)
        REFERENCES rail_network_nodes(node_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_junction_edges_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE CASCADE,

    CONSTRAINT chk_junction_edges_role
        CHECK (
            edge_role IN (
                'INCOMING',
                'OUTGOING'
            )
        ),

    CONSTRAINT uq_junction_edges
        UNIQUE (
            junction_id,
            edge_id,
            edge_role
        )
);


CREATE INDEX IF NOT EXISTS idx_junction_edges_junction
    ON junction_edges(junction_id);

CREATE INDEX IF NOT EXISTS idx_junction_edges_edge
    ON junction_edges(edge_id);


-- ============================================================
-- 14. junction_route_conflicts
-- ============================================================

CREATE TABLE IF NOT EXISTS junction_route_conflicts (
    junction_conflict_id   BIGINT GENERATED ALWAYS AS IDENTITY,

    junction_id            BIGINT NOT NULL,

    edge_a_id              BIGINT NOT NULL,
    edge_b_id              BIGINT NOT NULL,

    constraint_id          BIGINT,

    conflict_type          VARCHAR(20) NOT NULL,

    min_headway_s          INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT pk_junction_route_conflicts
        PRIMARY KEY (junction_conflict_id),

    CONSTRAINT fk_junction_conflicts_junction
        FOREIGN KEY (junction_id)
        REFERENCES junctions(junction_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_junction_conflicts_edge_a
        FOREIGN KEY (edge_a_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_junction_conflicts_edge_b
        FOREIGN KEY (edge_b_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_junction_conflicts_constraint
        FOREIGN KEY (constraint_id)
        REFERENCES constraints(constraint_id)
        ON DELETE SET NULL,

    CONSTRAINT chk_junction_conflicts_order
        CHECK (edge_a_id < edge_b_id),

    CONSTRAINT uq_junction_route_conflicts
        UNIQUE (
            junction_id,
            edge_a_id,
            edge_b_id,
            conflict_type
        ),

    CONSTRAINT chk_junction_conflicts_type
        CHECK (
            conflict_type IN (
                'CROSSING',
                'MERGE',
                'DIVERGE',
                'FOULING'
            )
        ),

    CONSTRAINT chk_junction_conflicts_headway
        CHECK (min_headway_s >= 0)
);


-- ============================================================
-- 15. signal_edges
-- ============================================================

CREATE TABLE IF NOT EXISTS signal_edges (
    signal_edge_id          BIGINT GENERATED ALWAYS AS IDENTITY,

    signal_id               BIGINT NOT NULL,
    edge_id                 BIGINT NOT NULL,

    block_section_id        BIGINT,
    junction_id             BIGINT,

    topology_version_id     BIGINT NOT NULL,

    direction               VARCHAR(20) NOT NULL,

    offset_m                NUMERIC(12,3) NOT NULL,

    valid_from              TIMESTAMPTZ NOT NULL,
    valid_to                TIMESTAMPTZ,

    CONSTRAINT pk_signal_edges
        PRIMARY KEY (signal_edge_id),

    CONSTRAINT fk_signal_edges_signal
        FOREIGN KEY (signal_id)
        REFERENCES signals(signal_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_signal_edges_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_signal_edges_block_section
        FOREIGN KEY (block_section_id)
        REFERENCES block_sections(block_section_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_signal_edges_junction
        FOREIGN KEY (junction_id)
        REFERENCES junctions(junction_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_signal_edges_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_signal_edges
        UNIQUE (
            signal_id,
            topology_version_id
        ),

    CONSTRAINT chk_signal_edges_direction
        CHECK (
            direction IN (
                'FORWARD',
                'REVERSE'
            )
        ),

    CONSTRAINT chk_signal_edges_offset
        CHECK (offset_m >= 0),

    CONSTRAINT chk_signal_edges_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        )
);


-- ============================================================
-- 16. depots_yards
-- ============================================================

CREATE TABLE IF NOT EXISTS depots_yards (
    depot_id             BIGINT GENERATED ALWAYS AS IDENTITY,

    station_id           BIGINT,
    division_id          BIGINT NOT NULL,
    dataset_id           BIGINT,

    depot_code           VARCHAR(100) NOT NULL,
    depot_name           VARCHAR(255) NOT NULL,

    depot_type           VARCHAR(40) NOT NULL,

    operating_status     VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',

    valid_from           TIMESTAMPTZ NOT NULL,
    valid_to             TIMESTAMPTZ,

    location_geom        geometry(Point, 4326) NOT NULL,
    boundary_geom        geometry(Polygon, 4326),

    CONSTRAINT pk_depots_yards
        PRIMARY KEY (depot_id),

    CONSTRAINT fk_depots_station
        FOREIGN KEY (station_id)
        REFERENCES stations(station_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_depots_division
        FOREIGN KEY (division_id)
        REFERENCES railway_divisions(division_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_depots_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT uq_depots_code
        UNIQUE (depot_code),

    CONSTRAINT chk_depots_type
        CHECK (
            depot_type IN (
                'maintenance_depot',
                'siding',
                'stabling_yard',
                'material_dump',
                'tower_wagon_base'
            )
        ),

    CONSTRAINT chk_depots_status
        CHECK (
            operating_status IN (
                'ACTIVE',
                'LIMITED',
                'CLOSED'
            )
        ),

    CONSTRAINT chk_depots_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        )
);


CREATE INDEX IF NOT EXISTS idx_depots_location
    ON depots_yards USING GIST(location_geom);

CREATE INDEX IF NOT EXISTS idx_depots_boundary
    ON depots_yards USING GIST(boundary_geom);


-- ============================================================
-- 17. geo_hazard_zones
-- ============================================================

CREATE TABLE IF NOT EXISTS geo_hazard_zones (
    hazard_zone_id       BIGINT GENERATED ALWAYS AS IDENTITY,

    severity_id          BIGINT NOT NULL,
    dataset_id           BIGINT,

    hazard_type          VARCHAR(40) NOT NULL,
    name                 VARCHAR(255) NOT NULL,

    confidence           NUMERIC(5,4) NOT NULL,

    status               VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',

    valid_from           TIMESTAMPTZ NOT NULL,
    valid_to             TIMESTAMPTZ,

    seasonal_months      INTEGER[],

    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    geom                 geometry(MultiPolygon, 4326) NOT NULL,

    CONSTRAINT pk_geo_hazard_zones
        PRIMARY KEY (hazard_zone_id),

    CONSTRAINT fk_hazards_severity
        FOREIGN KEY (severity_id)
        REFERENCES severity_levels(severity_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_hazards_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT chk_hazards_type
        CHECK (
            hazard_type IN (
                'flood',
                'landslide',
                'fog',
                'cyclone',
                'monsoon_restriction',
                'construction',
                'protected_area',
                'geological_risk',
                'other_temporary'
            )
        ),

    CONSTRAINT chk_hazards_confidence
        CHECK (
            confidence BETWEEN 0 AND 1
        ),

    CONSTRAINT chk_hazards_status
        CHECK (
            status IN (
                'ACTIVE',
                'FORECAST',
                'EXPIRED',
                'WITHDRAWN'
            )
        ),

    CONSTRAINT chk_hazards_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        ),

    CONSTRAINT chk_hazards_seasonal_months
        CHECK (
            seasonal_months IS NULL
            OR seasonal_months <@ ARRAY[
                1,2,3,4,5,6,
                7,8,9,10,11,12
            ]::INTEGER[]
        ),

    CONSTRAINT chk_hazards_geom
        CHECK (
            ST_IsValid(geom)
            AND NOT ST_IsEmpty(geom)
            AND ST_SRID(geom) = 4326
        )
);


CREATE INDEX IF NOT EXISTS idx_hazards_geom
    ON geo_hazard_zones USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_hazards_status
    ON geo_hazard_zones(status);


-- ============================================================
-- 18. planned_block_footprints
-- ============================================================

CREATE TABLE IF NOT EXISTS planned_block_footprints (
    footprint_id          BIGINT GENERATED ALWAYS AS IDENTITY,

    block_id              BIGINT NOT NULL,
    track_id              BIGINT NOT NULL,

    edge_id               BIGINT,
    dataset_id            BIGINT,

    from_km               NUMERIC(10,3) NOT NULL,
    to_km                 NUMERIC(10,3) NOT NULL,

    direction             VARCHAR(10) NOT NULL,

    geometry_source       VARCHAR(30) NOT NULL,

    footprint_status      VARCHAR(20) NOT NULL DEFAULT 'DRAFT',

    is_geometry_valid     BOOLEAN NOT NULL DEFAULT FALSE,

    buffer_m              NUMERIC(10,3) NOT NULL DEFAULT 0,

    valid_from            TIMESTAMPTZ NOT NULL,
    valid_to              TIMESTAMPTZ,

    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    line_geom             geometry(LineString, 4326) NOT NULL,

    buffer_geom           geometry(Polygon, 4326),

    CONSTRAINT pk_planned_block_footprints
        PRIMARY KEY (footprint_id),

    CONSTRAINT fk_footprints_block
        FOREIGN KEY (block_id)
        REFERENCES planned_blocks(block_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_footprints_track
        FOREIGN KEY (track_id)
        REFERENCES tracks(track_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_footprints_block_track
        FOREIGN KEY (block_id, track_id)
        REFERENCES planned_block_tracks(block_id, track_id),

    CONSTRAINT fk_footprints_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_footprints_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT chk_footprints_km
        CHECK (to_km > from_km),

    CONSTRAINT chk_footprints_direction
        CHECK (
            direction IN (
                'FORWARD',
                'REVERSE',
                'BOTH'
            )
        ),

    CONSTRAINT chk_footprints_geometry_source
        CHECK (
            geometry_source IN (
                'DERIVED_FROM_KM',
                'SURVEYED',
                'MANUAL_DRAW',
                'IMPORTED'
            )
        ),

    CONSTRAINT chk_footprints_status
        CHECK (
            footprint_status IN (
                'DRAFT',
                'ACTIVE',
                'RELEASED',
                'CANCELLED',
                'SUPERSEDED'
            )
        ),

    CONSTRAINT chk_footprints_buffer
        CHECK (buffer_m >= 0),

    CONSTRAINT chk_footprints_validity
        CHECK (
            valid_to IS NULL
            OR valid_to > valid_from
        ),

    CONSTRAINT chk_footprints_line_geom
        CHECK (
            ST_IsValid(line_geom)
            AND NOT ST_IsEmpty(line_geom)
            AND ST_SRID(line_geom) = 4326
        )
);


CREATE UNIQUE INDEX IF NOT EXISTS uq_active_block_footprint
ON planned_block_footprints (
    block_id,
    track_id,
    from_km,
    to_km
)
WHERE footprint_status = 'ACTIVE';


CREATE INDEX IF NOT EXISTS idx_footprints_line_geom
    ON planned_block_footprints USING GIST(line_geom);

CREATE INDEX IF NOT EXISTS idx_footprints_buffer_geom
    ON planned_block_footprints USING GIST(buffer_geom);

CREATE INDEX IF NOT EXISTS idx_footprints_block
    ON planned_block_footprints(block_id);


-- ============================================================
-- 19. maintenance_job_locations
-- ============================================================

CREATE TABLE IF NOT EXISTS maintenance_job_locations (
    job_location_id       BIGINT GENERATED ALWAYS AS IDENTITY,

    job_id                BIGINT NOT NULL,

    track_id              BIGINT,
    asset_id              BIGINT,
    edge_id               BIGINT,
    dataset_id            BIGINT,

    location_type         VARCHAR(20) NOT NULL,

    from_km               NUMERIC(10,3),
    to_km                 NUMERIC(10,3),

    geometry_type         VARCHAR(20) NOT NULL,

    accuracy_m             NUMERIC(10,3),
    safety_buffer_m       NUMERIC(10,3) NOT NULL DEFAULT 0,

    planned_start         TIMESTAMPTZ NOT NULL,
    planned_end           TIMESTAMPTZ NOT NULL,

    geom                  geometry(Geometry, 4326) NOT NULL,

    CONSTRAINT pk_maintenance_job_locations
        PRIMARY KEY (job_location_id),

    CONSTRAINT fk_job_locations_job
        FOREIGN KEY (job_id)
        REFERENCES maintenance_jobs(job_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_job_locations_track
        FOREIGN KEY (track_id)
        REFERENCES tracks(track_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_job_locations_asset
        FOREIGN KEY (asset_id)
        REFERENCES assets(asset_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_job_locations_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_job_locations_dataset
        FOREIGN KEY (dataset_id)
        REFERENCES geo_datasets(dataset_id)
        ON DELETE SET NULL,

    CONSTRAINT chk_job_locations_type
        CHECK (
            location_type IN (
                'POINT_ASSET',
                'TRACK_RANGE'
            )
        ),

    CONSTRAINT chk_job_locations_point
        CHECK (
            location_type <> 'POINT_ASSET'
            OR (
                asset_id IS NOT NULL
                AND GeometryType(geom) = 'POINT'
            )
        ),

    CONSTRAINT chk_job_locations_track_range
        CHECK (
            location_type <> 'TRACK_RANGE'
            OR (
                track_id IS NOT NULL
                AND from_km IS NOT NULL
                AND to_km > from_km
                AND GeometryType(geom) = 'LINESTRING'
            )
        ),

    CONSTRAINT chk_job_locations_geometry_type
        CHECK (
            geometry_type IN (
                'POINT',
                'LINESTRING'
            )
        ),

    CONSTRAINT chk_job_locations_accuracy
        CHECK (
            accuracy_m IS NULL
            OR accuracy_m >= 0
        ),

    CONSTRAINT chk_job_locations_buffer
        CHECK (safety_buffer_m >= 0),

    CONSTRAINT chk_job_locations_time
        CHECK (planned_end > planned_start),

    CONSTRAINT chk_job_locations_geom
        CHECK (
            ST_IsValid(geom)
            AND NOT ST_IsEmpty(geom)
            AND ST_SRID(geom) = 4326
        )
);


CREATE INDEX IF NOT EXISTS idx_job_locations_geom
    ON maintenance_job_locations USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_job_locations_job
    ON maintenance_job_locations(job_id);

CREATE INDEX IF NOT EXISTS idx_job_locations_track
    ON maintenance_job_locations(track_id);


-- ============================================================
-- 20. safety_isolation_zones
-- ============================================================

CREATE TABLE IF NOT EXISTS safety_isolation_zones (
    zone_id              BIGINT GENERATED ALWAYS AS IDENTITY,

    isolation_id         BIGINT NOT NULL,
    possession_id        BIGINT,

    block_id             BIGINT NOT NULL,
    job_id               BIGINT,

    track_id             BIGINT NOT NULL,

    zone_type            VARCHAR(30) NOT NULL,

    valid_from           TIMESTAMPTZ NOT NULL,
    valid_to             TIMESTAMPTZ NOT NULL,

    geom                 geometry(Polygon, 4326) NOT NULL,

    CONSTRAINT pk_safety_isolation_zones
        PRIMARY KEY (zone_id),

    CONSTRAINT fk_isolation_zones_isolation
        FOREIGN KEY (isolation_id)
        REFERENCES safety_isolations(isolation_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_isolation_zones_possession
        FOREIGN KEY (possession_id)
        REFERENCES block_possessions(possession_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_isolation_zones_block
        FOREIGN KEY (block_id)
        REFERENCES planned_blocks(block_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_isolation_zones_job
        FOREIGN KEY (job_id)
        REFERENCES maintenance_jobs(job_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_isolation_zones_track
        FOREIGN KEY (track_id)
        REFERENCES tracks(track_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_isolation_zones_type
        CHECK (
            zone_type IN (
                'traction_section',
                'signal_protection',
                'track_circuit',
                'speed_restriction'
            )
        ),

    CONSTRAINT chk_isolation_zones_validity
        CHECK (valid_to > valid_from),

    CONSTRAINT chk_isolation_zones_geom
        CHECK (
            ST_IsValid(geom)
            AND NOT ST_IsEmpty(geom)
            AND ST_SRID(geom) = 4326
        )
);


CREATE INDEX IF NOT EXISTS idx_isolation_zones_geom
    ON safety_isolation_zones USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_isolation_zones_block
    ON safety_isolation_zones(block_id);


-- ============================================================
-- 21. job_isolation_checks
-- ============================================================

CREATE TABLE IF NOT EXISTS job_isolation_checks (
    check_id             BIGINT GENERATED ALWAYS AS IDENTITY,

    job_location_id      BIGINT NOT NULL,

    zone_id              BIGINT,

    run_id               BIGINT,
    violation_id         BIGINT,

    is_inside            BOOLEAN,

    result_status        VARCHAR(20) NOT NULL,

    checked_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_job_isolation_checks
        PRIMARY KEY (check_id),

    CONSTRAINT fk_job_checks_location
        FOREIGN KEY (job_location_id)
        REFERENCES maintenance_job_locations(job_location_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_job_checks_zone
        FOREIGN KEY (zone_id)
        REFERENCES safety_isolation_zones(zone_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_job_checks_run
        FOREIGN KEY (run_id)
        REFERENCES ai_runs(run_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_job_checks_violation
        FOREIGN KEY (violation_id)
        REFERENCES constraint_violations(violation_id)
        ON DELETE SET NULL,

    CONSTRAINT chk_job_checks_status
        CHECK (
            result_status IN (
                'PASS',
                'FAIL',
                'NO_ZONE'
            )
        ),

    CONSTRAINT chk_job_checks_violation
        CHECK (
            result_status = 'PASS'
            OR violation_id IS NOT NULL
        )
);


CREATE INDEX IF NOT EXISTS idx_job_isolation_checks_location
    ON job_isolation_checks(job_location_id);

CREATE INDEX IF NOT EXISTS idx_job_isolation_checks_run
    ON job_isolation_checks(run_id);


-- ============================================================
-- 22. train_positions
-- ============================================================
-- HIGH VOLUME TABLE
--
-- ~43 million rows/day at:
-- 5,000 trains × 1 position / 10 seconds
--
-- Monthly partitions.
-- ============================================================

CREATE TABLE IF NOT EXISTS train_positions (
    position_id             BIGINT GENERATED ALWAYS AS IDENTITY,

    train_id                BIGINT NOT NULL,
    movement_id             BIGINT,

    edge_id                 BIGINT,
    simulation_id           BIGINT,

    recorded_at             TIMESTAMPTZ NOT NULL,
    received_at             TIMESTAMPTZ NOT NULL,

    sequence_no             BIGINT,

    position_source         VARCHAR(30) NOT NULL,

    data_quality_status     VARCHAR(20) NOT NULL,

    accuracy_m              NUMERIC(10,3),
    speed_kmph              NUMERIC(8,3),
    heading_deg             NUMERIC(7,3),

    geom                    geometry(Point, 4326) NOT NULL,

    CONSTRAINT pk_train_positions
        PRIMARY KEY (
            position_id,
            recorded_at
        ),

    CONSTRAINT fk_train_positions_train
        FOREIGN KEY (train_id)
        REFERENCES trains(train_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_train_positions_movement
        FOREIGN KEY (movement_id)
        REFERENCES train_movements(movement_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_train_positions_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_train_positions_simulation
        FOREIGN KEY (simulation_id)
        REFERENCES simulation_runs(simulation_id)
        ON DELETE CASCADE,

    CONSTRAINT chk_train_positions_source
        CHECK (
            position_source IN (
                'GPS',
                'TRACK_CIRCUIT',
                'SIGNALLING_SYSTEM',
                'STATION_EVENT',
                'MANUAL',
                'SIMULATION'
            )
        ),

    CONSTRAINT chk_train_positions_simulation
        CHECK (
            (
                position_source = 'SIMULATION'
            )
            =
            (
                simulation_id IS NOT NULL
            )
        ),

    CONSTRAINT chk_train_positions_quality
        CHECK (
            data_quality_status IN (
                'VALID',
                'DELAYED',
                'SUSPECT',
                'ESTIMATED',
                'REJECTED'
            )
        ),

    CONSTRAINT chk_train_positions_measurements
        CHECK (
            accuracy_m IS NULL OR accuracy_m >= 0
        ),

    CONSTRAINT chk_train_positions_speed
        CHECK (
            speed_kmph IS NULL OR speed_kmph >= 0
        ),

    CONSTRAINT chk_train_positions_heading
        CHECK (
            heading_deg IS NULL
            OR heading_deg BETWEEN 0 AND 360
        ),

    CONSTRAINT uq_train_positions_sequence
        UNIQUE (
            train_id,
            position_source,
            recorded_at,
            sequence_no
        ),

    CONSTRAINT chk_train_positions_geom
        CHECK (
            ST_IsValid(geom)
            AND NOT ST_IsEmpty(geom)
            AND ST_SRID(geom) = 4326
        )
)
PARTITION BY RANGE (recorded_at);


-- Example monthly partitions.
-- Create additional partitions using the same pattern.

CREATE TABLE IF NOT EXISTS train_positions_2026_11
PARTITION OF train_positions
FOR VALUES FROM ('2026-11-01 00:00:00+00')
             TO   ('2026-12-01 00:00:00+00');


CREATE TABLE IF NOT EXISTS train_positions_default
PARTITION OF train_positions
DEFAULT;


CREATE INDEX IF NOT EXISTS idx_train_positions_train_time
    ON train_positions(train_id, recorded_at);

CREATE INDEX IF NOT EXISTS idx_train_positions_edge_time
    ON train_positions(edge_id, recorded_at);

CREATE INDEX IF NOT EXISTS idx_train_positions_movement_time
    ON train_positions(movement_id, recorded_at);

CREATE INDEX IF NOT EXISTS idx_train_positions_geom
    ON train_positions USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_train_positions_recorded_brin
    ON train_positions USING BRIN(recorded_at);


-- ============================================================
-- 23. edge_occupancy
-- ============================================================

CREATE TABLE IF NOT EXISTS edge_occupancy (
    occupancy_id            BIGINT GENERATED ALWAYS AS IDENTITY,

    entry_time              TIMESTAMPTZ NOT NULL,

    train_id                BIGINT NOT NULL,
    movement_id             BIGINT,

    edge_id                 BIGINT NOT NULL,

    simulation_id           BIGINT,

    exit_time               TIMESTAMPTZ,

    direction               VARCHAR(10) NOT NULL,

    occupancy_status        VARCHAR(20) NOT NULL,

    CONSTRAINT pk_edge_occupancy
        PRIMARY KEY (
            occupancy_id,
            entry_time
        ),

    CONSTRAINT fk_edge_occupancy_train
        FOREIGN KEY (train_id)
        REFERENCES trains(train_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_edge_occupancy_movement
        FOREIGN KEY (movement_id)
        REFERENCES train_movements(movement_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_edge_occupancy_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_edge_occupancy_simulation
        FOREIGN KEY (simulation_id)
        REFERENCES simulation_runs(simulation_id)
        ON DELETE CASCADE,

    CONSTRAINT chk_edge_occupancy_time
        CHECK (
            exit_time IS NULL
            OR exit_time > entry_time
        ),

    CONSTRAINT chk_edge_occupancy_direction
        CHECK (
            direction IN (
                'FORWARD',
                'REVERSE'
            )
        ),

    CONSTRAINT chk_edge_occupancy_status
        CHECK (
            occupancy_status IN (
                'PLANNED',
                'PREDICTED',
                'ACTUAL',
                'SIMULATED'
            )
        ),

    CONSTRAINT chk_edge_occupancy_simulation
        CHECK (
            (
                occupancy_status = 'SIMULATED'
            )
            =
            (
                simulation_id IS NOT NULL
            )
        )
)
PARTITION BY RANGE (entry_time);


CREATE TABLE IF NOT EXISTS edge_occupancy_2026_11
PARTITION OF edge_occupancy
FOR VALUES FROM ('2026-11-01 00:00:00+00')
             TO   ('2026-12-01 00:00:00+00');


CREATE TABLE IF NOT EXISTS edge_occupancy_default
PARTITION OF edge_occupancy
DEFAULT;


CREATE INDEX IF NOT EXISTS idx_edge_occupancy_train_time
    ON edge_occupancy(train_id, entry_time);

CREATE INDEX IF NOT EXISTS idx_edge_occupancy_edge_time
    ON edge_occupancy(
        edge_id,
        entry_time
    );

CREATE INDEX IF NOT EXISTS idx_edge_occupancy_overlap
ON edge_occupancy
USING GIST (
    edge_id,
    tstzrange(
        entry_time,
        COALESCE(
            exit_time,
            'infinity'::TIMESTAMPTZ
        ),
        '[)'
    )
);

-- IMPORTANT:
-- No EXCLUDE constraint here.
--
-- Multiple trains are legally allowed on an edge when:
-- edge.capacity_trains > 1.
--
-- Conflict detection should count overlapping occupancy
-- intervals and compare the count with capacity_trains.


-- ============================================================
-- 24. movement_routes
-- ============================================================

CREATE TABLE IF NOT EXISTS movement_routes (
    movement_route_id       BIGINT GENERATED ALWAYS AS IDENTITY,

    movement_id             BIGINT NOT NULL,

    route_id                BIGINT,
    alt_route_id            BIGINT,

    topology_version_id     BIGINT NOT NULL,

    route_role              VARCHAR(20) NOT NULL,

    route_version_no       INTEGER NOT NULL,

    route_status            VARCHAR(20) NOT NULL,

    created_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_movement_routes
        PRIMARY KEY (movement_route_id),

    CONSTRAINT fk_movement_routes_movement
        FOREIGN KEY (movement_id)
        REFERENCES train_movements(movement_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_movement_routes_route
        FOREIGN KEY (route_id)
        REFERENCES routes(route_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_movement_routes_alt_route
        FOREIGN KEY (alt_route_id)
        REFERENCES alternative_routes(alt_route_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_movement_routes_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_movement_routes_version
        UNIQUE (
            movement_id,
            route_role,
            route_version_no
        ),

    CONSTRAINT chk_movement_routes_role
        CHECK (
            route_role IN (
                'PLANNED',
                'ACTUAL',
                'ALTERNATIVE'
            )
        ),

    CONSTRAINT chk_movement_routes_status
        CHECK (
            route_status IN (
                'PROPOSED',
                'APPROVED',
                'ACTIVE',
                'COMPLETED',
                'REJECTED',
                'SUPERSEDED'
            )
        ),

    CONSTRAINT chk_movement_routes_alt
        CHECK (
            route_role <> 'ALTERNATIVE'
            OR alt_route_id IS NOT NULL
        )
);


CREATE INDEX IF NOT EXISTS idx_movement_routes_movement
    ON movement_routes(movement_id);

CREATE INDEX IF NOT EXISTS idx_movement_routes_topology
    ON movement_routes(topology_version_id);


-- ============================================================
-- 25. movement_route_edges
-- ============================================================

CREATE TABLE IF NOT EXISTS movement_route_edges (
    movement_route_edge_id  BIGINT GENERATED ALWAYS AS IDENTITY,

    movement_route_id      BIGINT NOT NULL,
    edge_id                BIGINT NOT NULL,

    sequence_no            INTEGER NOT NULL,

    direction              VARCHAR(10) NOT NULL,

    expected_entry        TIMESTAMPTZ NOT NULL,
    expected_exit         TIMESTAMPTZ,

    CONSTRAINT pk_movement_route_edges
        PRIMARY KEY (movement_route_edge_id),

    CONSTRAINT fk_movement_route_edges_route
        FOREIGN KEY (movement_route_id)
        REFERENCES movement_routes(movement_route_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_movement_route_edges_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_movement_route_edges_sequence
        UNIQUE (
            movement_route_id,
            sequence_no
        ),

    CONSTRAINT chk_movement_route_edges_direction
        CHECK (
            direction IN (
                'FORWARD',
                'REVERSE'
            )
        ),

    CONSTRAINT chk_movement_route_edges_time
        CHECK (
            expected_exit IS NULL
            OR expected_exit > expected_entry
        )
);


CREATE INDEX IF NOT EXISTS idx_movement_route_edges_edge
    ON movement_route_edges(edge_id);


-- ============================================================
-- 26. conflict_locations
-- ============================================================

CREATE TABLE IF NOT EXISTS conflict_locations (
    conflict_location_id   BIGINT GENERATED ALWAYS AS IDENTITY,

    conflict_id            BIGINT NOT NULL,

    footprint_id           BIGINT,
    edge_id                BIGINT,

    location_role          VARCHAR(30) NOT NULL,

    overlap_length_m       NUMERIC(12,3),

    created_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    geom                   geometry(Geometry, 4326) NOT NULL,

    CONSTRAINT pk_conflict_locations
        PRIMARY KEY (conflict_location_id),

    CONSTRAINT fk_conflict_locations_conflict
        FOREIGN KEY (conflict_id)
        REFERENCES conflicts(conflict_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_conflict_locations_footprint
        FOREIGN KEY (footprint_id)
        REFERENCES planned_block_footprints(footprint_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_conflict_locations_edge
        FOREIGN KEY (edge_id)
        REFERENCES rail_network_edges(edge_id)
        ON DELETE SET NULL,

    CONSTRAINT chk_conflict_locations_role
        CHECK (
            location_role IN (
                'OVERLAP_POINT',
                'OVERLAP_STRETCH',
                'HAZARD_INTERSECTION',
                'TRAIN_PROXIMITY'
            )
        ),

    CONSTRAINT chk_conflict_locations_length
        CHECK (
            overlap_length_m IS NULL
            OR overlap_length_m >= 0
        ),

    CONSTRAINT chk_conflict_locations_geom
        CHECK (
            ST_IsValid(geom)
            AND NOT ST_IsEmpty(geom)
            AND ST_SRID(geom) = 4326
        )
);


CREATE INDEX IF NOT EXISTS idx_conflict_locations_geom
    ON conflict_locations USING GIST(geom);

CREATE INDEX IF NOT EXISTS idx_conflict_locations_conflict
    ON conflict_locations(conflict_id);


-- ============================================================
-- 27. conflict_hazards
-- ============================================================

CREATE TABLE IF NOT EXISTS conflict_hazards (
    conflict_hazard_id     BIGINT GENERATED ALWAYS AS IDENTITY,

    conflict_id            BIGINT NOT NULL,
    hazard_zone_id         BIGINT NOT NULL,

    CONSTRAINT pk_conflict_hazards
        PRIMARY KEY (conflict_hazard_id),

    CONSTRAINT fk_conflict_hazards_conflict
        FOREIGN KEY (conflict_id)
        REFERENCES conflicts(conflict_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_conflict_hazards_hazard
        FOREIGN KEY (hazard_zone_id)
        REFERENCES geo_hazard_zones(hazard_zone_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_conflict_hazards
        UNIQUE (
            conflict_id,
            hazard_zone_id
        )
);


-- ============================================================
-- 28. simulation_topology_versions
-- ============================================================

CREATE TABLE IF NOT EXISTS simulation_topology_versions (
    sim_topology_id        BIGINT GENERATED ALWAYS AS IDENTITY,

    simulation_id          BIGINT NOT NULL,
    topology_version_id    BIGINT NOT NULL,

    CONSTRAINT pk_simulation_topology_versions
        PRIMARY KEY (sim_topology_id),

    CONSTRAINT fk_sim_topology_simulation
        FOREIGN KEY (simulation_id)
        REFERENCES simulation_runs(simulation_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_sim_topology_version
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_simulation_topology
        UNIQUE (simulation_id)
);


CREATE INDEX IF NOT EXISTS idx_sim_topology_version
    ON simulation_topology_versions(topology_version_id);


-- ============================================================
-- 29. spatial_feature_definitions
-- ============================================================

CREATE TABLE IF NOT EXISTS spatial_feature_definitions (
    feature_def_id            BIGINT GENERATED ALWAYS AS IDENTITY,

    subject_entity_type_id    BIGINT NOT NULL,

    feature_name              VARCHAR(150) NOT NULL,

    description               TEXT,

    unit                      VARCHAR(50),

    sql_function              TEXT NOT NULL,

    is_active                 BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT pk_spatial_feature_definitions
        PRIMARY KEY (feature_def_id),

    CONSTRAINT fk_spatial_feature_def_entity_type
        FOREIGN KEY (subject_entity_type_id)
        REFERENCES entity_types(entity_type_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_spatial_feature_name
        UNIQUE (feature_name)
);


CREATE INDEX IF NOT EXISTS idx_spatial_feature_def_entity
    ON spatial_feature_definitions(subject_entity_type_id);


-- ============================================================
-- 30. spatial_feature_values
-- ============================================================

CREATE TABLE IF NOT EXISTS spatial_feature_values (
    feature_value_id       BIGINT GENERATED ALWAYS AS IDENTITY,

    feature_def_id         BIGINT NOT NULL,
    entity_type_id         BIGINT NOT NULL,

    topology_version_id    BIGINT NOT NULL,

    ai_run_id              BIGINT,

    subject_id             BIGINT NOT NULL,

    as_of_time             TIMESTAMPTZ,

    value_num              NUMERIC,

    computed_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_spatial_feature_values
        PRIMARY KEY (feature_value_id),

    CONSTRAINT fk_spatial_feature_values_definition
        FOREIGN KEY (feature_def_id)
        REFERENCES spatial_feature_definitions(feature_def_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_spatial_feature_values_entity_type
        FOREIGN KEY (entity_type_id)
        REFERENCES entity_types(entity_type_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_spatial_feature_values_topology
        FOREIGN KEY (topology_version_id)
        REFERENCES network_topology_versions(topology_version_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_spatial_feature_values_ai_run
        FOREIGN KEY (ai_run_id)
        REFERENCES ai_runs(run_id)
        ON DELETE SET NULL,

    CONSTRAINT uq_spatial_feature_values
        UNIQUE (
            feature_def_id,
            entity_type_id,
            subject_id,
            as_of_time
        )
);


CREATE INDEX IF NOT EXISTS idx_spatial_feature_values_subject
    ON spatial_feature_values(
        entity_type_id,
        subject_id
    );

CREATE INDEX IF NOT EXISTS idx_spatial_feature_values_topology
    ON spatial_feature_values(topology_version_id);

CREATE INDEX IF NOT EXISTS idx_spatial_feature_values_ai_run
    ON spatial_feature_values(ai_run_id);

--31 geo_hazard_zones
CREATE TABLE IF NOT EXISTS geo_hazard_zones (

    hazard_zone_id BIGINT GENERATED ALWAYS AS IDENTITY,

    hazard_code VARCHAR(100) NOT NULL,
    hazard_name VARCHAR(255) NOT NULL,

    hazard_type VARCHAR(50) NOT NULL,
    severity VARCHAR(20) NOT NULL,

    description TEXT,

    geom GEOMETRY(MULTIPOLYGON, 4326) NOT NULL,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    effective_from TIMESTAMPTZ,
    effective_to TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

	
	
    CONSTRAINT pk_geo_hazard_zones
        PRIMARY KEY (hazard_zone_id),

    CONSTRAINT uq_geo_hazard_zones_code
        UNIQUE (hazard_code),

    CONSTRAINT chk_hazard_severity
        CHECK (
            severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')
        ),

    CONSTRAINT chk_hazard_validity
        CHECK (
            effective_to IS NULL
            OR effective_from IS NULL
            OR effective_to > effective_from
        )
		
);
CREATE INDEX IF NOT EXISTS
idx_geo_hazard_zones_geom
ON geo_hazard_zones
USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_geo_hazard_zones_is_active
ON geo_hazard_zones(is_active);

-- ============================================================
-- END OF MIGRATION 014
-- ============================================================