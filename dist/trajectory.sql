-- =============================================================================
-- Trajectory Platform — Complete Setup SQL
-- =============================================================================
-- Aftermarket service analytics for building technology.
-- Schema: trajectory (customers, contracts, equipment, revenue)
--
-- Prerequisites:
--   - CSV files docker-cp'd to /tmp/ by setup-trajectory.sh
--   - JSX files docker-cp'd to /tmp/ by setup-trajectory.sh
--   - psql variable :encrypted_creds passed by setup-trajectory.sh
-- =============================================================================

-- ============================================================================
-- 1. Schema and Tables
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS trajectory;

CREATE TABLE IF NOT EXISTS trajectory.customer_master (
  id                   SERIAL PRIMARY KEY,
  cust_id              INTEGER NOT NULL UNIQUE,
  customer_name        VARCHAR(200),
  building_type        VARCHAR(100),
  region               VARCHAR(50),
  country              VARCHAR(10),
  city                 VARCHAR(100),
  account_manager      VARCHAR(100),
  account_tier         VARCHAR(20),
  contract_status      VARCHAR(20),
  equipment_count      INTEGER,
  sqft_managed         INTEGER,
  continued_business   VARCHAR(50)
);
CREATE INDEX IF NOT EXISTS idx_traj_cm_region ON trajectory.customer_master (region);
CREATE INDEX IF NOT EXISTS idx_traj_cm_tier ON trajectory.customer_master (account_tier);
CREATE INDEX IF NOT EXISTS idx_traj_cm_status ON trajectory.customer_master (contract_status);

CREATE TABLE IF NOT EXISTS trajectory.service_contracts (
  id                   SERIAL PRIMARY KEY,
  contract_id          VARCHAR(50) NOT NULL UNIQUE,
  cust_id              INTEGER NOT NULL REFERENCES trajectory.customer_master(cust_id),
  contract_type        VARCHAR(20),
  service_line         VARCHAR(100),
  start_date           DATE,
  end_date             DATE,
  annual_value         NUMERIC(18,2),
  status               VARCHAR(20),
  equipment_covered    INTEGER,
  renewal_probability  NUMERIC(5,2)
);
CREATE INDEX IF NOT EXISTS idx_traj_sc_cust ON trajectory.service_contracts (cust_id);
CREATE INDEX IF NOT EXISTS idx_traj_sc_type ON trajectory.service_contracts (contract_type);
CREATE INDEX IF NOT EXISTS idx_traj_sc_status ON trajectory.service_contracts (status);

CREATE TABLE IF NOT EXISTS trajectory.equipment_installed_base (
  id                   SERIAL PRIMARY KEY,
  equipment_id         VARCHAR(50) NOT NULL UNIQUE,
  cust_id              INTEGER NOT NULL REFERENCES trajectory.customer_master(cust_id),
  equipment_type       VARCHAR(100),
  manufacturer         VARCHAR(100),
  model                VARCHAR(100),
  install_date         DATE,
  warranty_expiry      DATE,
  service_status       VARCHAR(20),
  age_years            INTEGER,
  efficiency_rating    NUMERIC(5,2),
  connected_iot        VARCHAR(5)
);
CREATE INDEX IF NOT EXISTS idx_traj_eq_cust ON trajectory.equipment_installed_base (cust_id);
CREATE INDEX IF NOT EXISTS idx_traj_eq_type ON trajectory.equipment_installed_base (equipment_type);

CREATE TABLE IF NOT EXISTS trajectory.service_revenue_monthly (
  id                   SERIAL PRIMARY KEY,
  cust_id              INTEGER NOT NULL,
  year                 INTEGER NOT NULL,
  month                INTEGER NOT NULL,
  psa_revenue          NUMERIC(18,2),
  lm_revenue           NUMERIC(18,2),
  connected_revenue    NUMERIC(18,2),
  parts_revenue        NUMERIC(18,2),
  total_revenue        NUMERIC(18,2)
);
CREATE INDEX IF NOT EXISTS idx_traj_srm_cust ON trajectory.service_revenue_monthly (cust_id);
CREATE INDEX IF NOT EXISTS idx_traj_srm_ym ON trajectory.service_revenue_monthly (year, month);

CREATE TABLE IF NOT EXISTS trajectory.service_revenue_by_type (
  id                   SERIAL PRIMARY KEY,
  cust_id              INTEGER NOT NULL,
  year                 INTEGER NOT NULL,
  service_type         VARCHAR(20) NOT NULL,
  revenue              NUMERIC(18,2),
  margin_pct           NUMERIC(5,2)
);
CREATE INDEX IF NOT EXISTS idx_traj_srt_cust ON trajectory.service_revenue_by_type (cust_id);
CREATE INDEX IF NOT EXISTS idx_traj_srt_type ON trajectory.service_revenue_by_type (service_type);

CREATE TABLE IF NOT EXISTS trajectory.service_revenue_by_region (
  id                   SERIAL PRIMARY KEY,
  year                 INTEGER NOT NULL,
  quarter              VARCHAR(5) NOT NULL,
  region               VARCHAR(20) NOT NULL,
  psa_revenue          NUMERIC(18,2),
  lm_revenue           NUMERIC(18,2),
  connected_revenue    NUMERIC(18,2),
  parts_revenue        NUMERIC(18,2),
  total_revenue        NUMERIC(18,2),
  contract_count       INTEGER,
  equipment_serviced   INTEGER
);
CREATE INDEX IF NOT EXISTS idx_traj_srr_region ON trajectory.service_revenue_by_region (region);
CREATE INDEX IF NOT EXISTS idx_traj_srr_yq ON trajectory.service_revenue_by_region (year, quarter);

-- ============================================================================
-- 2. Data Import
-- ============================================================================

TRUNCATE trajectory.customer_master RESTART IDENTITY CASCADE;
COPY trajectory.customer_master (cust_id, customer_name, building_type, region, country, city, account_manager, account_tier, contract_status, equipment_count, sqft_managed, continued_business)
FROM '/tmp/customer_master.csv' WITH (FORMAT csv, HEADER true, NULL '');

TRUNCATE trajectory.service_contracts RESTART IDENTITY;
COPY trajectory.service_contracts (contract_id, cust_id, contract_type, service_line, start_date, end_date, annual_value, status, equipment_covered, renewal_probability)
FROM '/tmp/service_contracts.csv' WITH (FORMAT csv, HEADER true, NULL '');

TRUNCATE trajectory.equipment_installed_base RESTART IDENTITY;
COPY trajectory.equipment_installed_base (equipment_id, cust_id, equipment_type, manufacturer, model, install_date, warranty_expiry, service_status, age_years, efficiency_rating, connected_iot)
FROM '/tmp/equipment_installed_base.csv' WITH (FORMAT csv, HEADER true, NULL '');

TRUNCATE trajectory.service_revenue_monthly RESTART IDENTITY;
COPY trajectory.service_revenue_monthly (cust_id, year, month, psa_revenue, lm_revenue, connected_revenue, parts_revenue, total_revenue)
FROM '/tmp/service_revenue_monthly.csv' WITH (FORMAT csv, HEADER true, NULL '');

TRUNCATE trajectory.service_revenue_by_type RESTART IDENTITY;
COPY trajectory.service_revenue_by_type (cust_id, year, service_type, revenue, margin_pct)
FROM '/tmp/service_revenue_by_type.csv' WITH (FORMAT csv, HEADER true, NULL '');

TRUNCATE trajectory.service_revenue_by_region RESTART IDENTITY;
COPY trajectory.service_revenue_by_region (year, quarter, region, psa_revenue, lm_revenue, connected_revenue, parts_revenue, total_revenue, contract_count, equipment_serviced)
FROM '/tmp/service_revenue_by_region.csv' WITH (FORMAT csv, HEADER true, NULL '');

-- ============================================================================
-- 3. Datasource Registration
-- ============================================================================

DO $$
BEGIN
  INSERT INTO public.data_sources (
    id, name, data_source_type, paradigm,
    connection_config, credentials_encrypted, metadata, is_deleted
  )
  VALUES (
    '00000000-0000-0000-0000-000000000051',
    'Trajectory (Aftermarket Services)',
    'postgres',
    'sql',
    '{"host":"supabase-db","port":5432,"database":"postgres","schema":"trajectory"}'::jsonb,
    NULL,
    '{"description":"Building technology aftermarket service analytics. Contains customer accounts, service contracts (PSA/L&M/Connected), equipment installed base, and revenue by type/region/month for 2024-2025.","adapter":{"schema_mode":"auto","graphql_namespace":"si_trajectory","schema_refresh":"on-startup","endpoint_url":"http://sql-postgres-00000001:4012/graphql","sdl_url":"http://sql-postgres-00000001:4012/sdl"}}'::jsonb,
    false
  )
  ON CONFLICT (id) DO UPDATE SET
    name = EXCLUDED.name,
    connection_config = EXCLUDED.connection_config,
    metadata = EXCLUDED.metadata,
    is_deleted = false;
END $$;

UPDATE public.data_sources
SET credentials_encrypted = :encrypted_creds
WHERE id = '00000000-0000-0000-0000-000000000051';

-- ============================================================================
-- 4. Semantic Layer
-- ============================================================================

DO $$
DECLARE
  v_layer_id uuid;
  v_config jsonb := '{
  "hints": {
    "edge": {
      "CustomerMaster.contracts": "Get all service contracts for this customer. Returns PSA, L&M, and Connected service agreements with annual values and renewal probabilities.",
      "CustomerMaster.equipment": "Get the installed equipment base for this customer. Returns HVAC, BMS, and IoT equipment with age, efficiency, and connectivity status.",
      "CustomerMaster.revenueMonthly": "Get monthly service revenue breakdown for this customer by PSA, L&M, Connected, and Parts.",
      "CustomerMaster.revenueByType": "Get annual service revenue by type (PSA, L&M, Connected, Parts) with margin percentages.",
      "ServiceContract.customer": "Get the customer master record with account tier, region, and building type.",
      "ServiceContract.equipment": "Get equipment covered by this contract.",
      "EquipmentInstalledBase.customer": "Get the customer who owns this equipment.",
      "EquipmentInstalledBase.contracts": "Get service contracts covering this equipment.",
      "ServiceRevenueMonthly.customer": "Get the customer for this revenue record.",
      "ServiceRevenueByType.customer": "Get the customer for this revenue breakdown.",
      "ServiceRevenueByRegion.details": "Regional quarterly aggregates. No customer-level join needed."
    },
    "type": {
      "CustomerMaster": "Customer dimension table for building owners/operators. Key fields: cust_id, customer_name, building_type, region, account_tier (Platinum/Gold/Silver/Bronze), contract_status, equipment_count, sqft_managed. Use for filtering and grouping service data.",
      "ServiceContract": "Active service agreements. Types: PSA (Planned Service Agreement), L&M (Labor & Materials), Connected (IoT/Digital). Key fields: contract_type, annual_value, status, renewal_probability. Use for pipeline and retention analysis.",
      "EquipmentInstalledBase": "Installed HVAC and building equipment. Key fields: equipment_type, manufacturer, age_years, efficiency_rating, connected_iot. Use for maintenance planning and upgrade targeting.",
      "ServiceRevenueMonthly": "Monthly revenue by service line per customer. Columns: psa_revenue, lm_revenue, connected_revenue, parts_revenue, total_revenue. Use for trend analysis.",
      "ServiceRevenueByType": "Annual revenue per customer per service type with margin. Use for profitability analysis and service mix optimization.",
      "ServiceRevenueByRegion": "Quarterly regional aggregates. Use for geographic performance comparison across Americas, EMEA, APAC."
    },
    "field": {
      "CustomerMaster.cust_id": "Unique customer identifier.",
      "CustomerMaster.building_type": "Primary building use. Values: Commercial Office, Mixed Use, Industrial/Logistics, Retail, Life Science/Office, Residential.",
      "CustomerMaster.region": "Geographic region: Americas, EMEA, APAC.",
      "CustomerMaster.account_tier": "Customer value tier: Platinum, Gold, Silver, Bronze.",
      "CustomerMaster.contract_status": "Overall status: Active, At-Risk.",
      "CustomerMaster.equipment_count": "Number of equipment units at customer sites.",
      "CustomerMaster.sqft_managed": "Total square footage under management.",
      "ServiceContract.contract_type": "PSA = Planned Service Agreement (recurring), L&M = Labor & Materials (project), Connected = IoT/Digital services.",
      "ServiceContract.annual_value": "Annual contract value in USD.",
      "ServiceContract.status": "Active, Renewal Due, At-Risk, Expired.",
      "ServiceContract.renewal_probability": "AI-predicted renewal likelihood (0.0 to 1.0).",
      "EquipmentInstalledBase.equipment_type": "Chiller, AHU, Rooftop Unit, BMS Controller, Fire Panel, VAV Controller, etc.",
      "EquipmentInstalledBase.age_years": "Years since installation.",
      "EquipmentInstalledBase.efficiency_rating": "Current operating efficiency (0.0 to 1.0). Below 0.80 suggests replacement.",
      "EquipmentInstalledBase.connected_iot": "Yes/No — whether connected to OpenBlue IoT platform.",
      "ServiceRevenueByType.service_type": "PSA, L&M, Connected, Parts.",
      "ServiceRevenueByType.margin_pct": "Gross margin as decimal (0.42 = 42%).",
      "ServiceRevenueByRegion.quarter": "Q1, Q2, Q3, Q4."
    }
  },
  "policy": {
    "maxLimit": 1000
  },
  "sources": {
    "si_trajectory": {
      "fieldMappings": {
        "CustomerMaster": {
          "cust_id": { "alias": "custId" },
          "customer_name": { "alias": "customerName" },
          "building_type": { "alias": "buildingType" },
          "account_manager": { "alias": "accountManager" },
          "account_tier": { "alias": "accountTier" },
          "contract_status": { "alias": "contractStatus" },
          "equipment_count": { "alias": "equipmentCount" },
          "sqft_managed": { "alias": "sqftManaged" },
          "continued_business": { "alias": "continuedBusiness" }
        },
        "ServiceContract": {
          "contract_id": { "alias": "contractId" },
          "cust_id": { "alias": "custId" },
          "contract_type": { "alias": "contractType" },
          "service_line": { "alias": "serviceLine" },
          "start_date": { "alias": "startDate" },
          "end_date": { "alias": "endDate" },
          "annual_value": { "alias": "annualValue" },
          "equipment_covered": { "alias": "equipmentCovered" },
          "renewal_probability": { "alias": "renewalProbability" }
        },
        "EquipmentInstalledBase": {
          "equipment_id": { "alias": "equipmentId" },
          "cust_id": { "alias": "custId" },
          "equipment_type": { "alias": "equipmentType" },
          "install_date": { "alias": "installDate" },
          "warranty_expiry": { "alias": "warrantyExpiry" },
          "service_status": { "alias": "serviceStatus" },
          "age_years": { "alias": "ageYears" },
          "efficiency_rating": { "alias": "efficiencyRating" },
          "connected_iot": { "alias": "connectedIot" }
        },
        "ServiceRevenueMonthly": {
          "cust_id": { "alias": "custId" },
          "psa_revenue": { "alias": "psaRevenue" },
          "lm_revenue": { "alias": "lmRevenue" },
          "connected_revenue": { "alias": "connectedRevenue" },
          "parts_revenue": { "alias": "partsRevenue" },
          "total_revenue": { "alias": "totalRevenue" }
        },
        "ServiceRevenueByType": {
          "cust_id": { "alias": "custId" },
          "service_type": { "alias": "serviceType" },
          "margin_pct": { "alias": "marginPct" }
        },
        "ServiceRevenueByRegion": {
          "psa_revenue": { "alias": "psaRevenue" },
          "lm_revenue": { "alias": "lmRevenue" },
          "connected_revenue": { "alias": "connectedRevenue" },
          "parts_revenue": { "alias": "partsRevenue" },
          "total_revenue": { "alias": "totalRevenue" },
          "contract_count": { "alias": "contractCount" },
          "equipment_serviced": { "alias": "equipmentServiced" }
        }
      }
    }
  },
  "version": 1,
  "description": "Building technology aftermarket service analytics.\n\nTable routing:\n- \"Top customers by service revenue?\" -> service_revenue_by_type JOIN customer_master\n- \"Which contracts are expiring?\" -> service_contracts (filter status = ''Renewal Due'')\n- \"At-risk accounts?\" -> customer_master (filter contract_status = ''At-Risk'')\n- \"Monthly revenue trend?\" -> service_revenue_monthly\n- \"Revenue by service type?\" -> service_revenue_by_type\n- \"Regional performance?\" -> service_revenue_by_region\n- \"Equipment needing replacement?\" -> equipment_installed_base (filter efficiency_rating < 0.80)\n- \"IoT penetration?\" -> equipment_installed_base (filter connected_iot)\n- \"PSA vs L&M mix?\" -> service_revenue_by_type (group by service_type)\n- \"Contract renewal pipeline?\" -> service_contracts (filter renewal_probability)",
  "semanticEdges": {
    "si_trajectory_CustomerMaster.contracts": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_serviceContracts",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-many",
      "description": "Service contracts for this customer"
    },
    "si_trajectory_CustomerMaster.equipment": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_equipmentInstalledBases",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-many",
      "description": "Installed equipment for this customer"
    },
    "si_trajectory_CustomerMaster.revenueMonthly": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_serviceRevenueMonthlies",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-many",
      "description": "Monthly revenue for this customer"
    },
    "si_trajectory_CustomerMaster.revenueByType": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_serviceRevenueByTypes",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-many",
      "description": "Revenue by service type for this customer"
    },
    "si_trajectory_ServiceContract.customer": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_customerMasters",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-one",
      "description": "Customer who holds this contract"
    },
    "si_trajectory_EquipmentInstalledBase.customer": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_customerMasters",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-one",
      "description": "Customer who owns this equipment"
    },
    "si_trajectory_ServiceRevenueMonthly.customer": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_customerMasters",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-one",
      "description": "Customer for this revenue record"
    },
    "si_trajectory_ServiceRevenueByType.customer": {
      "input": { "where.cust_id": "$parent.cust_id" },
      "resolver": "si_trajectory_customerMasters",
      "fromSource": "si_trajectory",
      "cardinality": "one-to-one",
      "description": "Customer for this revenue breakdown"
    }
  },
  "enabledSources": [
    "si_trajectory"
  ]
}'::jsonb;
BEGIN
  SELECT id INTO v_layer_id
  FROM public.semantic_layers
  WHERE tenant_id = 'default'
    AND layer_name = 'trajectory'
    AND is_deleted = false;

  IF v_layer_id IS NULL THEN
    INSERT INTO public.semantic_layers (tenant_id, layer_name, config_json, is_active)
    VALUES ('default', 'trajectory', v_config, true);
  ELSE
    UPDATE public.semantic_layers
    SET config_json = v_config, is_active = true, updated_at = NOW()
    WHERE id = v_layer_id;
  END IF;
END $$;

-- ============================================================================
-- 5. Dashboards
-- ============================================================================

DO $$
BEGIN

INSERT INTO public.dashboards (id, name, description, icon, gradient, layout_settings, is_system, is_deleted)
VALUES (
  '00000000-0000-0000-0000-000000000060',
  'Strategic Level — CEO',
  'Value creation opportunities and growth lever tracking for the CEO. Shows revenue bridge, M&A targets, and AI transformation progress.',
  'Target',
  'linear-gradient(135deg, #7c3aed, #4f46e5)',
  jsonb_build_object(
    'type', 'custom',
    'code', pg_read_file('/tmp/trajectory_strategic.jsx'),
    'version', 1,
    'fullScreen', false,
    'agreed', true
  ),
  true,
  false
)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name, description = EXCLUDED.description,
  icon = EXCLUDED.icon, gradient = EXCLUDED.gradient,
  layout_settings = EXCLUDED.layout_settings, is_system = EXCLUDED.is_system, is_deleted = false;

INSERT INTO public.dashboards (id, name, description, icon, gradient, layout_settings, is_system, is_deleted)
VALUES (
  '00000000-0000-0000-0000-000000000061',
  'Functional Level — VP Aftermarket',
  'Aftermarket service growth objectives. Tracks PSA/L&M attach rates, service contract pipeline, regional performance, and customer health.',
  'Layers',
  'linear-gradient(135deg, #2563eb, #1d4ed8)',
  jsonb_build_object(
    'type', 'custom',
    'code', pg_read_file('/tmp/trajectory_functional.jsx'),
    'version', 1,
    'fullScreen', false,
    'agreed', true
  ),
  true,
  false
)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name, description = EXCLUDED.description,
  icon = EXCLUDED.icon, gradient = EXCLUDED.gradient,
  layout_settings = EXCLUDED.layout_settings, is_system = EXCLUDED.is_system, is_deleted = false;

INSERT INTO public.dashboards (id, name, description, icon, gradient, layout_settings, is_system, is_deleted)
VALUES (
  '00000000-0000-0000-0000-000000000062',
  'Execution Level — Sales Rep',
  'Aftermarket service goals with initiative tracking and top contracts to close. Features AI Sales Agent with knowledge graph.',
  'Zap',
  'linear-gradient(135deg, #059669, #10b981)',
  jsonb_build_object(
    'type', 'custom',
    'code', pg_read_file('/tmp/trajectory_execution.jsx'),
    'version', 1,
    'fullScreen', false,
    'agreed', true
  ),
  true,
  false
)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name, description = EXCLUDED.description,
  icon = EXCLUDED.icon, gradient = EXCLUDED.gradient,
  layout_settings = EXCLUDED.layout_settings, is_system = EXCLUDED.is_system, is_deleted = false;

INSERT INTO public.dashboard_role_access (dashboard_id, role_id, permission)
SELECT '00000000-0000-0000-0000-000000000060', r.id, 'view'
FROM public.roles r WHERE r.name IN ('admin', 'technical-leader', 'business-leader')
ON CONFLICT DO NOTHING;

INSERT INTO public.dashboard_role_access (dashboard_id, role_id, permission)
SELECT '00000000-0000-0000-0000-000000000061', r.id, 'view'
FROM public.roles r WHERE r.name IN ('admin', 'technical-leader', 'business-leader')
ON CONFLICT DO NOTHING;

INSERT INTO public.dashboard_role_access (dashboard_id, role_id, permission)
SELECT '00000000-0000-0000-0000-000000000062', r.id, 'view'
FROM public.roles r WHERE r.name IN ('admin', 'technical-leader', 'business-leader')
ON CONFLICT DO NOTHING;

END $$;

-- ============================================================================
-- 6. Summary
-- ============================================================================

SELECT 'customer_master' AS table_name, COUNT(*) AS rows FROM trajectory.customer_master
UNION ALL SELECT 'service_contracts', COUNT(*) FROM trajectory.service_contracts
UNION ALL SELECT 'equipment_installed_base', COUNT(*) FROM trajectory.equipment_installed_base
UNION ALL SELECT 'service_revenue_monthly', COUNT(*) FROM trajectory.service_revenue_monthly
UNION ALL SELECT 'service_revenue_by_type', COUNT(*) FROM trajectory.service_revenue_by_type
UNION ALL SELECT 'service_revenue_by_region', COUNT(*) FROM trajectory.service_revenue_by_region
ORDER BY table_name;
