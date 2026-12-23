using System.Data;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

/// <summary>
/// Idempotently creates and extends PostgreSQL tables for Workshop Management,
/// Stock Entry Batches, SKU/Batch Numbering Config, Company Branding,
/// Customer Reservations/Payments/Returns, and Staff CRUD Permissions.
/// </summary>
public static class ErpSchemaBootstrap
{
    private static volatile bool _ensured;
    private static readonly SemaphoreSlim Gate = new(1, 1);

    public static async Task EnsureAsync(DbContext db, CancellationToken ct)
    {
        if (_ensured || !db.Database.IsRelational()) return;

        await Gate.WaitAsync(ct);
        try
        {
            if (_ensured) return;
            var conn = db.Database.GetDbConnection();
            var shouldClose = conn.State != ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = """
                    CREATE SCHEMA IF NOT EXISTS workshop;

                    DO $$
                    DECLARE
                        master_kind text;
                        master_table text;
                    BEGIN
                        FOREACH master_kind IN ARRAY ARRAY[
                            'metal', 'purity', 'item', 'design', 'stone',
                            'shade', 'size', 'location', 'hsn'
                        ] LOOP
                            master_table := master_kind || '_masters';
                            EXECUTE format(
                                'CREATE TABLE IF NOT EXISTS catalog.%I (
                                    id text PRIMARY KEY,
                                    tenant_id uuid NOT NULL,
                                    code text NOT NULL DEFAULT '''',
                                    name text NOT NULL,
                                    payload jsonb NOT NULL DEFAULT ''{}''::jsonb,
                                    is_active boolean NOT NULL DEFAULT true,
                                    created_at timestamptz NOT NULL DEFAULT now(),
                                    updated_at timestamptz NOT NULL DEFAULT now()
                                )', master_table);
                            EXECUTE format(
                                'CREATE INDEX IF NOT EXISTS %I ON catalog.%I (tenant_id, name)',
                                'ix_' || master_table || '_tenant_name', master_table);
                            IF to_regclass('catalog.master_entries') IS NOT NULL THEN
                                EXECUTE format(
                                    'INSERT INTO catalog.%I (id, tenant_id, code, name, payload, is_active, created_at, updated_at)
                                     SELECT id, tenant_id, code, name, payload, is_active, created_at, updated_at
                                     FROM catalog.master_entries WHERE kind = $1
                                     ON CONFLICT (id) DO UPDATE SET
                                        tenant_id = EXCLUDED.tenant_id,
                                        code = EXCLUDED.code,
                                        name = EXCLUDED.name,
                                        payload = EXCLUDED.payload,
                                        is_active = EXCLUDED.is_active,
                                        updated_at = EXCLUDED.updated_at', master_table)
                                    USING master_kind;
                            END IF;
                        END LOOP;
                        IF to_regclass('catalog.master_entries') IS NOT NULL THEN
                            DELETE FROM catalog.master_entries
                            WHERE kind IN ('metal', 'purity', 'item', 'design', 'stone', 'shade', 'size', 'location', 'hsn');
                        END IF;
                    END $$;

                    ALTER TABLE catalog.brands ADD COLUMN IF NOT EXISTS short_code text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.categories ADD COLUMN IF NOT EXISTS short_code text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.categories ADD COLUMN IF NOT EXISTS item_id text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.categories ADD COLUMN IF NOT EXISTS item_name text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.categories ADD COLUMN IF NOT EXISTS metal_name text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.categories ADD COLUMN IF NOT EXISTS purity_karat text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.categories ADD COLUMN IF NOT EXISTS hsn_code text NOT NULL DEFAULT '';

                    CREATE TABLE IF NOT EXISTS catalog.stock_entry_batches (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        batch_number text NOT NULL,
                        batch_label text NOT NULL DEFAULT '',
                        source_mode text NOT NULL DEFAULT 'manual',
                        status text NOT NULL DEFAULT 'open',
                        floor_name text NOT NULL DEFAULT '',
                        created_by_user_id uuid NULL,
                        created_by_name text NOT NULL DEFAULT '',
                        started_at timestamptz NOT NULL DEFAULT now(),
                        closed_at timestamptz NULL
                    );
                    CREATE UNIQUE INDEX IF NOT EXISTS ux_stock_entry_batches_num
                        ON catalog.stock_entry_batches (tenant_id, batch_number);

                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS item_name text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS short_item_code text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS design_name text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS floor_name text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS kaarigar_id text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS kaarigar_name text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS tare_weight1_mg integer NULL;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS tare_weight2_mg integer NULL;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS stone_count integer NOT NULL DEFAULT 0;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS stone_weight_mg integer NULL;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS stone_rate_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS stone_lines jsonb NOT NULL DEFAULT '[]'::jsonb;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS wastage_percent double precision NOT NULL DEFAULT 0;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS stock_status text NOT NULL DEFAULT 'available';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS reserved_for_customer_id uuid NULL;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS reserved_order_id uuid NULL;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS source_order_kind text NOT NULL DEFAULT 'none';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS source_order_id text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS source_consumption_id text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS batch_id uuid NULL;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS batch_number text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS created_by_user_id uuid NULL;
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS created_by_name text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS huid text NOT NULL DEFAULT '';
                    ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS dynamic_live_pricing boolean NOT NULL DEFAULT false;

                    CREATE TABLE IF NOT EXISTS platform.store_settings (
                        tenant_id uuid PRIMARY KEY,
                        company_name text NOT NULL DEFAULT '',
                        tagline text NOT NULL DEFAULT '',
                        logo_url text NOT NULL DEFAULT '',
                        address text NOT NULL DEFAULT '',
                        city text NOT NULL DEFAULT '',
                        state text NOT NULL DEFAULT '',
                        pincode text NOT NULL DEFAULT '',
                        gstin text NOT NULL DEFAULT '',
                        pan_no text NOT NULL DEFAULT '',
                        bis_reg_no text NOT NULL DEFAULT '',
                        phone text NOT NULL DEFAULT '',
                        email text NOT NULL DEFAULT '',
                        website text NOT NULL DEFAULT '',
                        bank_name text NOT NULL DEFAULT '',
                        account_no text NOT NULL DEFAULT '',
                        ifsc text NOT NULL DEFAULT '',
                        upi_id text NOT NULL DEFAULT '',
                        signatory_label text NOT NULL DEFAULT '',
                        terms_and_conditions text NOT NULL DEFAULT '',
                        card_display_config jsonb NOT NULL DEFAULT '{}'::jsonb,
                        updated_at timestamptz NOT NULL DEFAULT now()
                    );
                    ALTER TABLE platform.store_settings ADD COLUMN IF NOT EXISTS card_display_config jsonb NOT NULL DEFAULT '{}'::jsonb;

                    CREATE TABLE IF NOT EXISTS platform.sku_configs (
                        tenant_id uuid PRIMARY KEY,
                        sku_format_mode text NOT NULL DEFAULT 'alphanumeric',
                        seq_mode text NOT NULL DEFAULT 'numeric',
                        pattern text NOT NULL DEFAULT '{METAL}-{ITEM}-{SEQ}',
                        delimiter text NOT NULL DEFAULT '-',
                        seq_digits integer NOT NULL DEFAULT 4,
                        start_seq integer NOT NULL DEFAULT 1,
                        scope text NOT NULL DEFAULT 'per_prefix',
                        seq_counters jsonb NOT NULL DEFAULT '{}'::jsonb,
                        batch_format_mode text NOT NULL DEFAULT 'alphanumeric',
                        batch_seq_mode text NOT NULL DEFAULT 'numeric',
                        batch_pattern text NOT NULL DEFAULT '{PREFIX}-{YY}{MM}{DD}-{SEQ}',
                        batch_prefix text NOT NULL DEFAULT 'BAT',
                        batch_delimiter text NOT NULL DEFAULT '-',
                        batch_seq_digits integer NOT NULL DEFAULT 3,
                        batch_start_seq integer NOT NULL DEFAULT 1,
                        batch_reset_scope text NOT NULL DEFAULT 'daily',
                        batch_counters jsonb NOT NULL DEFAULT '{}'::jsonb,
                        customer_order_pattern text NOT NULL DEFAULT '{PREFIX}-{YYYY}-{RAND}',
                        customer_order_prefix text NOT NULL DEFAULT 'ORD',
                        custom_order_pattern text NOT NULL DEFAULT '{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}',
                        custom_order_prefix text NOT NULL DEFAULT 'CORD',
                        kaarigar_order_pattern text NOT NULL DEFAULT '{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}',
                        kaarigar_order_prefix text NOT NULL DEFAULT 'WO',
                        erp_order_pattern text NOT NULL DEFAULT '{PREFIX}-{YY}{MM}{DD}-{SEQ}',
                        erp_order_prefix text NOT NULL DEFAULT 'ERP',
                        erp_order_seq_digits integer NOT NULL DEFAULT 4,
                        erp_order_start_seq integer NOT NULL DEFAULT 1,
                        erp_order_reset_scope text NOT NULL DEFAULT 'daily',
                        erp_order_counters jsonb NOT NULL DEFAULT '{}'::jsonb,
                        updated_at timestamptz NOT NULL DEFAULT now()
                    );
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS customer_order_pattern text NOT NULL DEFAULT '{PREFIX}-{YYYY}-{RAND}';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS customer_order_prefix text NOT NULL DEFAULT 'ORD';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS custom_order_pattern text NOT NULL DEFAULT '{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS custom_order_prefix text NOT NULL DEFAULT 'CORD';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS kaarigar_order_pattern text NOT NULL DEFAULT '{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS kaarigar_order_prefix text NOT NULL DEFAULT 'WO';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS erp_order_pattern text NOT NULL DEFAULT '{PREFIX}-{YY}{MM}{DD}-{SEQ}';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS erp_order_prefix text NOT NULL DEFAULT 'ERP';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS erp_order_seq_digits integer NOT NULL DEFAULT 4;
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS erp_order_start_seq integer NOT NULL DEFAULT 1;
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS erp_order_reset_scope text NOT NULL DEFAULT 'daily';
                    ALTER TABLE platform.sku_configs ADD COLUMN IF NOT EXISTS erp_order_counters jsonb NOT NULL DEFAULT '{}'::jsonb;

                    CREATE TABLE IF NOT EXISTS platform.invoice_templates (
                        id text PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        doc_type text NOT NULL,
                        title text NOT NULL DEFAULT '',
                        accent_theme text NOT NULL DEFAULT 'gold',
                        paper_format text NOT NULL DEFAULT 'a4',
                        show_logo boolean NOT NULL DEFAULT true,
                        show_gstin boolean NOT NULL DEFAULT true,
                        show_terms boolean NOT NULL DEFAULT true,
                        show_tare boolean NOT NULL DEFAULT true,
                        show_stone_rate boolean NOT NULL DEFAULT true,
                        show_wa_mc boolean NOT NULL DEFAULT true,
                        show_huid boolean NOT NULL DEFAULT true,
                        show_dues boolean NOT NULL DEFAULT true,
                        updated_at timestamptz NOT NULL DEFAULT now()
                    );

                    CREATE TABLE IF NOT EXISTS identity.staff_permissions (
                        user_id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        user_name text NOT NULL DEFAULT '',
                        phone text NOT NULL DEFAULT '',
                        email text NOT NULL DEFAULT '',
                        role_label text NOT NULL DEFAULT 'Staff',
                        branch_floor text NOT NULL DEFAULT '',
                        is_active boolean NOT NULL DEFAULT true,
                        permissions jsonb NOT NULL DEFAULT '{}'::jsonb,
                        updated_at timestamptz NOT NULL DEFAULT now()
                    );

                    CREATE TABLE IF NOT EXISTS workshop.kaarigars (
                        id text PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        user_id uuid NULL,
                        name text NOT NULL,
                        phone text NOT NULL DEFAULT '',
                        email text NOT NULL DEFAULT '',
                        address text NOT NULL DEFAULT '',
                        specialization text NOT NULL DEFAULT '',
                        experience_years integer NOT NULL DEFAULT 0,
                        is_active boolean NOT NULL DEFAULT true,
                        visibility jsonb NOT NULL DEFAULT '{"orders":true,"payments":true,"designs":true,"delivery":false}'::jsonb,
                        notes text NOT NULL DEFAULT '',
                        created_at timestamptz NOT NULL DEFAULT now()
                    );

                    CREATE TABLE IF NOT EXISTS workshop.orders (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        order_number text NOT NULL,
                        status text NOT NULL DEFAULT 'draft',
                        kaarigar_id text NOT NULL DEFAULT '',
                        kaarigar_name text NOT NULL DEFAULT '',
                        customer_name text NOT NULL DEFAULT '',
                        customer_order_id uuid NULL,
                        expected_metal text NOT NULL DEFAULT '',
                        expected_item text NOT NULL DEFAULT '',
                        expected_design text NOT NULL DEFAULT '',
                        expected_purity text NOT NULL DEFAULT '',
                        hsn_code text NOT NULL DEFAULT '',
                        target_min_net_wt_mg integer NOT NULL DEFAULT 0,
                        target_max_net_wt_mg integer NOT NULL DEFAULT 0,
                        expected_stone_summary text NOT NULL DEFAULT '',
                        due_date timestamptz NULL,
                        notes text NOT NULL DEFAULT '',
                        created_by_user_id uuid NULL,
                        created_by_name text NOT NULL DEFAULT '',
                        created_at timestamptz NOT NULL DEFAULT now(),
                        updated_at timestamptz NOT NULL DEFAULT now()
                    );

                    CREATE TABLE IF NOT EXISTS workshop.order_materials (
                        id uuid PRIMARY KEY,
                        workshop_order_id uuid NOT NULL,
                        material_kind text NOT NULL DEFAULT 'metal_bar',
                        master_id text NOT NULL DEFAULT '',
                        label text NOT NULL DEFAULT '',
                        purity text NOT NULL DEFAULT '',
                        given_weight_mg integer NOT NULL DEFAULT 0,
                        given_count integer NOT NULL DEFAULT 0,
                        used_weight_mg integer NOT NULL DEFAULT 0,
                        used_count integer NOT NULL DEFAULT 0,
                        returned_weight_mg integer NOT NULL DEFAULT 0,
                        returned_count integer NOT NULL DEFAULT 0
                    );

                    CREATE TABLE IF NOT EXISTS workshop.consumption_logs (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        workshop_order_id uuid NOT NULL,
                        workshop_order_number text NOT NULL DEFAULT '',
                        customer_name text NOT NULL DEFAULT '',
                        customer_order_id uuid NULL,
                        kaarigar_id text NOT NULL DEFAULT '',
                        kaarigar_name text NOT NULL DEFAULT '',
                        consumed_at timestamptz NOT NULL DEFAULT now(),
                        consumed_by_user_id uuid NULL,
                        consumed_by_name text NOT NULL DEFAULT '',
                        consumption_type text NOT NULL DEFAULT 'partial',
                        item_name text NOT NULL DEFAULT '',
                        metal text NOT NULL DEFAULT '',
                        item_category text NOT NULL DEFAULT '',
                        design text NOT NULL DEFAULT '',
                        purity text NOT NULL DEFAULT '',
                        hsn_code text NOT NULL DEFAULT '',
                        gross_weight_mg integer NOT NULL DEFAULT 0,
                        tare_weight1_mg integer NOT NULL DEFAULT 0,
                        tare_weight2_mg integer NOT NULL DEFAULT 0,
                        stone_master_id text NOT NULL DEFAULT '',
                        stone_name text NOT NULL DEFAULT '',
                        stone_count_used integer NOT NULL DEFAULT 0,
                        stone_weight_mg integer NOT NULL DEFAULT 0,
                        stone_rate_minor bigint NOT NULL DEFAULT 0,
                        stone_count_returned integer NOT NULL DEFAULT 0,
                        stone_weight_returned_mg integer NOT NULL DEFAULT 0,
                        net_weight_mg integer NOT NULL DEFAULT 0,
                        wastage_percent double precision NOT NULL DEFAULT 0,
                        making_charge_kind text NOT NULL DEFAULT 'per_gram',
                        making_charge_value bigint NOT NULL DEFAULT 0,
                        labour_payable_minor bigint NOT NULL DEFAULT 0,
                        metal_returned_mg integer NOT NULL DEFAULT 0,
                        pushed_to_stock_product_id uuid NULL,
                        notes text NOT NULL DEFAULT ''
                    );

                    CREATE TABLE IF NOT EXISTS workshop.kaarigar_payments (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        kaarigar_id text NOT NULL,
                        kaarigar_name text NOT NULL DEFAULT '',
                        workshop_order_id uuid NULL,
                        workshop_order_number text NOT NULL DEFAULT '',
                        consumption_log_id uuid NULL,
                        amount_minor bigint NOT NULL DEFAULT 0,
                        payment_status text NOT NULL DEFAULT 'paid',
                        payment_mode text NOT NULL DEFAULT 'upi',
                        reference_no text NOT NULL DEFAULT '',
                        paid_at timestamptz NOT NULL DEFAULT now(),
                        created_by_user_id uuid NULL,
                        created_by_name text NOT NULL DEFAULT '',
                        notes text NOT NULL DEFAULT ''
                    );

                    ALTER TABLE workshop.kaarigars ADD COLUMN IF NOT EXISTS workshop_name text NOT NULL DEFAULT '';
                    ALTER TABLE workshop.kaarigars ADD COLUMN IF NOT EXISTS specialty text NOT NULL DEFAULT '';
                    ALTER TABLE workshop.kaarigars ADD COLUMN IF NOT EXISTS wastage_allowance_pct double precision NOT NULL DEFAULT 2.0;
                    ALTER TABLE workshop.kaarigars ADD COLUMN IF NOT EXISTS rate_per_gram_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.kaarigars ADD COLUMN IF NOT EXISTS pending_dues_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.kaarigars ADD COLUMN IF NOT EXISTS visibility jsonb NOT NULL DEFAULT '{"orders":true,"payments":true,"designs":true,"delivery":false}'::jsonb;

                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS metal text NOT NULL DEFAULT '';
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS purity text NOT NULL DEFAULT '';
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS issued_weight_mg integer NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS consumed_weight_mg integer NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS returned_weight_mg integer NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS issued_at timestamptz NOT NULL DEFAULT now();
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS revised_date timestamptz NULL;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS completed_at timestamptz NULL;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS custom_order_id uuid NULL;
                    CREATE UNIQUE INDEX IF NOT EXISTS ux_workshop_orders_custom_order
                        ON workshop.orders (custom_order_id)
                        WHERE custom_order_id IS NOT NULL;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS images_json text NOT NULL DEFAULT '[]';
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS videos_json text NOT NULL DEFAULT '[]';
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS kaarigar_can_edit boolean NOT NULL DEFAULT true;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS kaarigar_can_delete boolean NOT NULL DEFAULT false;
                    ALTER TABLE workshop.orders ADD COLUMN IF NOT EXISTS erp_order_number text NOT NULL DEFAULT '';

                    ALTER TABLE workshop.consumption_logs ADD COLUMN IF NOT EXISTS images_json text NOT NULL DEFAULT '[]';
                    ALTER TABLE workshop.consumption_logs ADD COLUMN IF NOT EXISTS videos_json text NOT NULL DEFAULT '[]';

                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS expected_delivery_date timestamptz NULL;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS revised_delivery_date timestamptz NULL;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS delivery_status text NOT NULL DEFAULT 'pending';
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS awaiting_stock boolean NOT NULL DEFAULT false;
                    ALTER TABLE ordering.order_items ADD COLUMN IF NOT EXISTS delivered_quantity integer NOT NULL DEFAULT 0;
                    CREATE TABLE IF NOT EXISTS ordering.order_delivery_updates (
                        id uuid PRIMARY KEY,
                        order_id uuid NOT NULL,
                        order_item_id uuid NOT NULL,
                        previous_quantity integer NOT NULL,
                        delivered_quantity integer NOT NULL,
                        changed_by_user_id uuid NULL,
                        changed_at timestamptz NOT NULL DEFAULT now()
                    );
                    CREATE INDEX IF NOT EXISTS ix_order_delivery_updates_order_changed
                        ON ordering.order_delivery_updates(order_id, changed_at DESC);

                    ALTER TABLE workshop.order_materials ADD COLUMN IF NOT EXISTS kind text NOT NULL DEFAULT 'metal_bar';
                    ALTER TABLE workshop.order_materials ADD COLUMN IF NOT EXISTS material_name text NOT NULL DEFAULT '';
                    ALTER TABLE workshop.order_materials ADD COLUMN IF NOT EXISTS qty_count integer NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.order_materials ADD COLUMN IF NOT EXISTS weight_mg integer NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.order_materials ADD COLUMN IF NOT EXISTS unit text NOT NULL DEFAULT 'grams';
                    ALTER TABLE workshop.order_materials ADD COLUMN IF NOT EXISTS rate_per_unit_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE workshop.order_materials ADD COLUMN IF NOT EXISTS notes text NOT NULL DEFAULT '';

                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS order_kind text NOT NULL DEFAULT 'standard';
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS rate_mode text NOT NULL DEFAULT 'fixed_rate';
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS locked_rate_per_gram_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS rate_locked_at timestamptz NULL;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS billed_rate_per_gram_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS paid_amount_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS balance_due_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS due_since_date timestamptz NULL;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS hold_expires_at timestamptz NULL;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS due_date timestamptz NULL;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS custom_spec jsonb NOT NULL DEFAULT '{}'::jsonb;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS billed_at timestamptz NULL;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS invoice_number text NOT NULL DEFAULT '';
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS old_gold_deduction_minor bigint NOT NULL DEFAULT 0;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS all_items_received boolean NOT NULL DEFAULT true;
                    ALTER TABLE ordering.orders ADD COLUMN IF NOT EXISTS erp_order_number text NOT NULL DEFAULT '';
                    ALTER TABLE ordering.custom_orders ADD COLUMN IF NOT EXISTS erp_order_number text NOT NULL DEFAULT '';
                    DO $$
                    BEGIN
                        IF EXISTS (
                            SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'ordering' AND table_name = 'orders' AND column_name = 'order_number'
                              AND character_maximum_length IS NOT NULL AND character_maximum_length < 120
                        ) THEN
                            ALTER TABLE ordering.orders ALTER COLUMN order_number TYPE varchar(120);
                        END IF;
                        IF EXISTS (
                            SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'ordering' AND table_name = 'custom_orders' AND column_name = 'custom_order_number'
                              AND character_maximum_length IS NOT NULL AND character_maximum_length < 120
                        ) THEN
                            ALTER TABLE ordering.custom_orders ALTER COLUMN custom_order_number TYPE varchar(120);
                        END IF;
                        IF EXISTS (
                            SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'catalog' AND table_name = 'gold_rates' AND column_name = 'metal'
                              AND character_maximum_length IS NOT NULL AND character_maximum_length < 80
                        ) THEN
                            ALTER TABLE catalog.gold_rates ALTER COLUMN metal TYPE varchar(80);
                        END IF;
                        IF EXISTS (
                            SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'catalog' AND table_name = 'gold_rates' AND column_name = 'karat'
                              AND character_maximum_length IS NOT NULL AND character_maximum_length < 120
                        ) THEN
                            ALTER TABLE catalog.gold_rates ALTER COLUMN karat TYPE varchar(120);
                        END IF;
                        IF EXISTS (
                            SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'catalog' AND table_name = 'gold_rates' AND column_name = 'source'
                              AND character_maximum_length IS NOT NULL AND character_maximum_length < 40
                        ) THEN
                            ALTER TABLE catalog.gold_rates ALTER COLUMN source TYPE varchar(40);
                        END IF;
                        IF EXISTS (
                            SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'catalog' AND table_name = 'products' AND column_name = 'metal'
                              AND character_maximum_length IS NOT NULL AND character_maximum_length < 80
                        ) THEN
                            ALTER TABLE catalog.products ALTER COLUMN metal TYPE varchar(80);
                        END IF;
                        IF EXISTS (
                            SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'catalog' AND table_name = 'products' AND column_name = 'purity'
                              AND character_maximum_length IS NOT NULL AND character_maximum_length < 120
                        ) THEN
                            ALTER TABLE catalog.products ALTER COLUMN purity TYPE varchar(120);
                        END IF;
                    END $$;
                    ALTER TABLE catalog.gold_rates DROP CONSTRAINT IF EXISTS ck_gold_rates_metal;

                    CREATE TABLE IF NOT EXISTS ordering.erp_customers (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        user_id uuid NULL,
                        name text NOT NULL,
                        firm_name text NOT NULL DEFAULT '',
                        phone text NOT NULL DEFAULT '',
                        email text NOT NULL DEFAULT '',
                        gstin text NOT NULL DEFAULT '',
                        customer_type text NOT NULL DEFAULT 'B2B Retailer',
                        address text NOT NULL DEFAULT '',
                        state text NOT NULL DEFAULT '',
                        pincode text NOT NULL DEFAULT '',
                        credit_limit_minor bigint NOT NULL DEFAULT 0,
                        loyalty_points integer NOT NULL DEFAULT 0,
                        created_at timestamptz NOT NULL DEFAULT now()
                    );

                    CREATE TABLE IF NOT EXISTS ordering.customer_payment_logs (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        order_id uuid NULL,
                        order_number text NOT NULL DEFAULT '',
                        invoice_number text NOT NULL DEFAULT '',
                        customer_id uuid NULL,
                        customer_name text NOT NULL DEFAULT '',
                        amount_minor bigint NOT NULL DEFAULT 0,
                        remaining_due_minor bigint NOT NULL DEFAULT 0,
                        payment_type text NOT NULL DEFAULT 'partial_installment',
                        payment_mode text NOT NULL DEFAULT 'upi',
                        reference_no text NOT NULL DEFAULT '',
                        receipt_no text NOT NULL DEFAULT '',
                        collected_by_user_id uuid NULL,
                        collected_by_name text NOT NULL DEFAULT '',
                        paid_at timestamptz NOT NULL DEFAULT now(),
                        notes text NOT NULL DEFAULT ''
                    );

                    CREATE TABLE IF NOT EXISTS ordering.sales_returns (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        return_number text NOT NULL,
                        invoice_number text NOT NULL DEFAULT '',
                        order_id uuid NULL,
                        product_id uuid NULL,
                        sku text NOT NULL DEFAULT '',
                        item_name text NOT NULL DEFAULT '',
                        customer_id uuid NULL,
                        customer_name text NOT NULL DEFAULT '',
                        disposition text NOT NULL DEFAULT 'restock',
                        refund_mode text NOT NULL DEFAULT 'upi',
                        refund_amount_minor bigint NOT NULL DEFAULT 0,
                        reason text NOT NULL DEFAULT '',
                        returned_by_user_id uuid NULL,
                        returned_by_name text NOT NULL DEFAULT '',
                        returned_at timestamptz NOT NULL DEFAULT now()
                    );

                    CREATE TABLE IF NOT EXISTS ordering.custom_invoices (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        invoice_number text NOT NULL,
                        doc_type text NOT NULL DEFAULT 'billing',
                        source_id text NOT NULL DEFAULT '',
                        customer_or_party_name text NOT NULL DEFAULT '',
                        party_phone text NOT NULL DEFAULT '',
                        party_gstin text NOT NULL DEFAULT '',
                        party_address text NOT NULL DEFAULT '',
                        payload jsonb NOT NULL DEFAULT '{}'::jsonb,
                        total_minor bigint NOT NULL DEFAULT 0,
                        paid_minor bigint NOT NULL DEFAULT 0,
                        due_minor bigint NOT NULL DEFAULT 0,
                        created_by_user_id uuid NULL,
                        created_by_name text NOT NULL DEFAULT '',
                        created_at timestamptz NOT NULL DEFAULT now()
                    );

                    -- Customer design requests. These were only ever declared in
                    -- an EF migration that never runs at startup, so the whole
                    -- custom-order flow failed with 42P01 "relation does not
                    -- exist" the moment a customer submitted one.
                    CREATE TABLE IF NOT EXISTS ordering.custom_orders (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        customer_id uuid NOT NULL,
                        custom_order_number text NOT NULL,
                        customer_name text NOT NULL DEFAULT '',
                        customer_phone text NOT NULL DEFAULT '',
                        status text NOT NULL DEFAULT 'draft',
                        review_notes text NULL,
                        estimated_total_minor bigint NULL,
                        expected_delivery_date timestamptz NULL,
                        reviewed_by uuid NULL,
                        reviewed_at timestamptz NULL,
                        created_at timestamptz NOT NULL DEFAULT now(),
                        updated_at timestamptz NOT NULL DEFAULT now(),
                        assigned_shop_order_id uuid NULL,
                        CONSTRAINT ck_custom_orders_status CHECK (
                            status IN ('draft','submitted','under_review','approved',
                                       'rejected','converted_to_shop_order')
                        )
                    );

                    ALTER TABLE ordering.custom_orders
                        ADD COLUMN IF NOT EXISTS revised_delivery_date timestamptz NULL;

                    CREATE INDEX IF NOT EXISTS ix_custom_orders_tenant_status
                        ON ordering.custom_orders (tenant_id, status);
                    CREATE INDEX IF NOT EXISTS ix_custom_orders_customer
                        ON ordering.custom_orders (customer_id, created_at DESC);

                    -- `text` (not jsonb) because the write path binds a plain
                    -- C# string through AddWithValue.
                    CREATE TABLE IF NOT EXISTS ordering.custom_order_items (
                        id uuid PRIMARY KEY,
                        custom_order_id uuid NOT NULL
                            REFERENCES ordering.custom_orders(id) ON DELETE CASCADE,
                        item_name text NOT NULL,
                        category text NULL,
                        metal text NULL,
                        purity text NULL,
                        design_reference text NULL,
                        design_images_json text NULL,
                        design_videos_json text NULL,
                        gross_weight_grams double precision NULL,
                        gross_weight_min_grams double precision NULL,
                        gross_weight_max_grams double precision NULL,
                        net_weight_grams double precision NULL,
                        net_weight_min_grams double precision NULL,
                        net_weight_max_grams double precision NULL,
                        stone_details text NULL,
                        stone_weight_grams double precision NULL,
                        stone_count integer NULL,
                        making_charges double precision NULL,
                        stone_charges double precision NULL,
                        estimated_rate_per_gram double precision NULL,
                        estimated_total double precision NULL,
                        quantity integer NOT NULL DEFAULT 1,
                        notes text NULL
                    );

                    ALTER TABLE ordering.custom_order_items
                        ADD COLUMN IF NOT EXISTS gross_weight_min_grams double precision NULL,
                        ADD COLUMN IF NOT EXISTS gross_weight_max_grams double precision NULL,
                        ADD COLUMN IF NOT EXISTS net_weight_min_grams double precision NULL,
                        ADD COLUMN IF NOT EXISTS net_weight_max_grams double precision NULL,
                        ADD COLUMN IF NOT EXISTS quantity integer NOT NULL DEFAULT 1;

                    CREATE INDEX IF NOT EXISTS ix_custom_order_items_order
                        ON ordering.custom_order_items (custom_order_id);

                    -- Single source of truth for the owner console's CMS state.
                    -- The Flutter app used to keep this blob in browser
                    -- localStorage (key cms.v1); it now lives here so a refresh
                    -- or a new device always reloads the same records.
                    CREATE TABLE IF NOT EXISTS platform.cms_state (
                        tenant_id uuid PRIMARY KEY,
                        payload jsonb NOT NULL DEFAULT '{}'::jsonb,
                        updated_at timestamptz NOT NULL DEFAULT now(),
                        updated_by uuid NULL
                    );

                    -- Per-user preferences (theme, font scale, business type,
                    -- recent searches, consent). Local storage is reserved for
                    -- the auto-login session only, so these live here too.
                    CREATE TABLE IF NOT EXISTS platform.user_prefs (
                        tenant_id uuid NOT NULL,
                        user_id uuid NOT NULL,
                        prefs jsonb NOT NULL DEFAULT '{}'::jsonb,
                        updated_at timestamptz NOT NULL DEFAULT now(),
                        CONSTRAINT pk_user_prefs PRIMARY KEY (tenant_id, user_id)
                    );

                    CREATE TABLE IF NOT EXISTS catalog.binary_media (
                        id uuid PRIMARY KEY,
                        data bytea NOT NULL,
                        content_type text NOT NULL DEFAULT 'image/jpeg',
                        filename text NOT NULL DEFAULT 'media.bin'
                    );

                    ALTER TABLE catalog.binary_media
                        ADD COLUMN IF NOT EXISTS tenant_id uuid NULL,
                        ADD COLUMN IF NOT EXISTS alt text NOT NULL DEFAULT '',
                        ADD COLUMN IF NOT EXISTS width integer NULL,
                        ADD COLUMN IF NOT EXISTS height integer NULL,
                        ADD COLUMN IF NOT EXISTS size_bytes bigint NULL,
                        ADD COLUMN IF NOT EXISTS variants_json jsonb NOT NULL DEFAULT '{}'::jsonb,
                        ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();

                    CREATE TABLE IF NOT EXISTS catalog.binary_media_variants (
                        media_id uuid NOT NULL REFERENCES catalog.binary_media(id) ON DELETE CASCADE,
                        variant text NOT NULL,
                        data bytea NOT NULL,
                        content_type text NOT NULL DEFAULT 'image/webp',
                        width integer NOT NULL,
                        height integer NOT NULL,
                        size_bytes bigint NOT NULL DEFAULT 0,
                        PRIMARY KEY (media_id, variant)
                    );

                    -- Performance indexes for high-volume ERP, Workshop, Billing, Catalog, and Media queries.
                    CREATE INDEX IF NOT EXISTS ix_workshop_orders_tenant_issued
                        ON workshop.orders (tenant_id, issued_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_workshop_orders_tenant_status_issued
                        ON workshop.orders (tenant_id, status, issued_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_workshop_orders_tenant_kaarigar
                        ON workshop.orders (tenant_id, kaarigar_id, issued_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_workshop_orders_tenant_cust_order
                        ON workshop.orders (tenant_id, customer_order_id) WHERE customer_order_id IS NOT NULL;
                    CREATE INDEX IF NOT EXISTS ix_workshop_orders_tenant_erp_no
                        ON workshop.orders (tenant_id, erp_order_number) WHERE erp_order_number <> '';
                    CREATE INDEX IF NOT EXISTS ix_workshop_orders_tenant_order_no
                        ON workshop.orders (tenant_id, order_number);
                    CREATE INDEX IF NOT EXISTS ix_workshop_orders_tenant_due
                        ON workshop.orders (tenant_id, due_date) WHERE due_date IS NOT NULL;
                    CREATE INDEX IF NOT EXISTS ix_workshop_order_materials_wo
                        ON workshop.order_materials (workshop_order_id);
                    CREATE INDEX IF NOT EXISTS ix_workshop_consumption_wo_consumed
                        ON workshop.consumption_logs (workshop_order_id, consumed_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_workshop_consumption_unstocked
                        ON workshop.consumption_logs (workshop_order_id) WHERE pushed_to_stock_product_id IS NULL;
                    CREATE INDEX IF NOT EXISTS ix_workshop_consumption_tenant_consumed
                        ON workshop.consumption_logs (tenant_id, consumed_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_workshop_consumption_tenant_kaarigar
                        ON workshop.consumption_logs (tenant_id, kaarigar_id, consumed_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_workshop_kaarigar_payments_tenant_kar
                        ON workshop.kaarigar_payments (tenant_id, kaarigar_id, paid_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_workshop_kaarigar_payments_wo
                        ON workshop.kaarigar_payments (workshop_order_id);
                    CREATE INDEX IF NOT EXISTS ix_workshop_kaarigars_tenant_user
                        ON workshop.kaarigars (tenant_id, user_id);
                    CREATE INDEX IF NOT EXISTS ix_workshop_kaarigars_tenant_active
                        ON workshop.kaarigars (tenant_id, is_active, name);

                    CREATE INDEX IF NOT EXISTS ix_orders_tenant_placed
                        ON ordering.orders (tenant_id, placed_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_orders_tenant_kind_placed
                        ON ordering.orders (tenant_id, order_kind, placed_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_orders_tenant_erp_no
                        ON ordering.orders (tenant_id, erp_order_number) WHERE erp_order_number <> '';
                    CREATE INDEX IF NOT EXISTS ix_orders_tenant_delivery_due
                        ON ordering.orders (tenant_id, delivery_status, expected_delivery_date);
                    CREATE INDEX IF NOT EXISTS ix_orders_tenant_balance_due
                        ON ordering.orders (tenant_id, due_since_date) WHERE balance_due_minor > 0;
                    CREATE INDEX IF NOT EXISTS ix_custom_orders_tenant_created
                        ON ordering.custom_orders (tenant_id, created_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_custom_orders_tenant_erp_no
                        ON ordering.custom_orders (tenant_id, erp_order_number) WHERE erp_order_number <> '';
                    CREATE INDEX IF NOT EXISTS ix_custom_orders_assigned_shop
                        ON ordering.custom_orders (assigned_shop_order_id) WHERE assigned_shop_order_id IS NOT NULL;
                    CREATE INDEX IF NOT EXISTS ix_erp_customers_tenant_user
                        ON ordering.erp_customers (tenant_id, user_id);
                    CREATE INDEX IF NOT EXISTS ix_erp_customers_tenant_phone
                        ON ordering.erp_customers (tenant_id, phone);
                    CREATE INDEX IF NOT EXISTS ix_erp_customers_tenant_name
                        ON ordering.erp_customers (tenant_id, name);
                    CREATE INDEX IF NOT EXISTS ix_customer_payment_logs_tenant_order
                        ON ordering.customer_payment_logs (tenant_id, order_id, paid_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_customer_payment_logs_tenant_cust
                        ON ordering.customer_payment_logs (tenant_id, customer_id, paid_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_custom_invoices_tenant_created
                        ON ordering.custom_invoices (tenant_id, created_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_custom_invoices_tenant_source
                        ON ordering.custom_invoices (tenant_id, source_id);
                    CREATE INDEX IF NOT EXISTS ix_custom_invoices_tenant_no
                        ON ordering.custom_invoices (tenant_id, invoice_number);
                    CREATE INDEX IF NOT EXISTS ix_sales_returns_tenant_returned
                        ON ordering.sales_returns (tenant_id, returned_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_sales_returns_order
                        ON ordering.sales_returns (order_id);

                    CREATE INDEX IF NOT EXISTS ix_products_tenant_stock_status
                        ON catalog.products (tenant_id, id) WHERE stock_status IS DISTINCT FROM 'available' AND deleted_at IS NULL;
                    CREATE INDEX IF NOT EXISTS ix_products_tenant_created
                        ON catalog.products (tenant_id, created_at DESC) WHERE deleted_at IS NULL;
                    CREATE INDEX IF NOT EXISTS ix_products_tenant_batch
                        ON catalog.products (tenant_id, batch_id) WHERE batch_id IS NOT NULL AND deleted_at IS NULL;
                    CREATE INDEX IF NOT EXISTS ix_stock_entry_batches_tenant_started
                        ON catalog.stock_entry_batches (tenant_id, started_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_binary_media_tenant_created
                        ON catalog.binary_media (tenant_id, created_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_brands_tenant_short_code
                        ON catalog.brands (tenant_id, lower(short_code)) WHERE short_code <> '';
                    CREATE INDEX IF NOT EXISTS ix_invoice_templates_tenant_doc
                        ON platform.invoice_templates (tenant_id, doc_type);
                    CREATE INDEX IF NOT EXISTS ix_staff_permissions_tenant_active
                        ON identity.staff_permissions (tenant_id, is_active);

                    CREATE TABLE IF NOT EXISTS ordering.transport_stocks (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        transport_number text NOT NULL,
                        customer_order_id uuid NULL,
                        customer_order_number text NULL,
                        workshop_order_id uuid NULL,
                        workshop_order_number text NULL,
                        customer_name text NOT NULL DEFAULT '',
                        customer_phone text NOT NULL DEFAULT '',
                        customer_address text NOT NULL DEFAULT '',
                        assigned_driver_name text NULL,
                        assigned_driver_phone text NULL,
                        vehicle_number text NULL,
                        transporter_name text NULL,
                        status text NOT NULL DEFAULT 'reserved',
                        packed_at timestamptz NULL,
                        shipped_at timestamptz NULL,
                        out_for_delivery_at timestamptz NULL,
                        delivered_at timestamptz NULL,
                        returned_at timestamptz NULL,
                        tracking_number text NULL,
                        eway_bill_number text NULL,
                        items_json jsonb NOT NULL DEFAULT '[]'::jsonb,
                        total_weight_grams double precision NOT NULL DEFAULT 0,
                        total_value double precision NOT NULL DEFAULT 0,
                        notes text NULL,
                        created_by_user_id uuid NULL,
                        created_by_name text NOT NULL DEFAULT '',
                        created_at timestamptz NOT NULL DEFAULT now(),
                        updated_at timestamptz NULL
                    );

                    CREATE INDEX IF NOT EXISTS ix_transport_stocks_tenant_created
                        ON ordering.transport_stocks (tenant_id, created_at DESC);
                    CREATE INDEX IF NOT EXISTS ix_transport_stocks_tenant_order
                        ON ordering.transport_stocks (tenant_id, customer_order_id)
                        WHERE customer_order_id IS NOT NULL;

                    -- Ensure imported/weight-based zero-price products compute live INR rates automatically.
                    UPDATE catalog.products
                    SET dynamic_live_pricing = true
                    WHERE pricing_mode = 'weight_based'
                      AND price_minor = 0
                      AND dynamic_live_pricing = false;

                    -- Additive rich media columns (existing rows default safely).
                    ALTER TABLE catalog.product_images
                        ADD COLUMN IF NOT EXISTS media_type text NOT NULL DEFAULT 'image',
                        ADD COLUMN IF NOT EXISTS poster_media_id uuid NULL,
                        ADD COLUMN IF NOT EXISTS duration_seconds integer NULL,
                        ADD COLUMN IF NOT EXISTS is_cover boolean NOT NULL DEFAULT false,
                        ADD COLUMN IF NOT EXISTS crop_json jsonb NULL;

                    ALTER TABLE catalog.products
                        ADD COLUMN IF NOT EXISTS card_media_layout text NOT NULL DEFAULT 'carousel',
                        ADD COLUMN IF NOT EXISTS is_featured_wide boolean NOT NULL DEFAULT false;

                    ALTER TABLE catalog.binary_media
                        ADD COLUMN IF NOT EXISTS storage_key text NULL,
                        ADD COLUMN IF NOT EXISTS cdn_url text NULL,
                        ADD COLUMN IF NOT EXISTS poster_storage_key text NULL,
                        ADD COLUMN IF NOT EXISTS duration_seconds integer NULL;

                    CREATE TABLE IF NOT EXISTS catalog.media_jobs (
                        id uuid PRIMARY KEY,
                        tenant_id uuid NOT NULL,
                        media_id uuid NOT NULL,
                        product_id uuid NULL,
                        source_key text NOT NULL,
                        media_type text NOT NULL, -- 'video' | 'gif' | 'image'
                        status text NOT NULL DEFAULT 'pending', -- pending | processing | ready | failed
                        attempts integer NOT NULL DEFAULT 0,
                        error_message text NULL,
                        created_at timestamptz NOT NULL DEFAULT now(),
                        updated_at timestamptz NOT NULL DEFAULT now()
                    );

                    CREATE INDEX IF NOT EXISTS ix_media_jobs_status_created
                        ON catalog.media_jobs (status, created_at ASC);

                    -- Ensure dedicated 'kaarigar' role exists.
                    INSERT INTO identity.roles (id, name)
                    VALUES ('01a20224-fabe-7a01-9f00-112233445566', 'kaarigar')
                    ON CONFLICT (name) DO NOTHING;

                    -- Repair swapped roles from earlier Excel bulk imports:
                    -- ensure imported ERP customers have 'customer' (not accidental 'seller_staff'),
                    -- and ensure imported kaarigars have 'kaarigar' (not accidental 'customer' or 'seller_staff').
                    INSERT INTO identity.user_roles (user_id, role_id)
                    SELECT DISTINCT ec.user_id, r.id
                    FROM ordering.erp_customers ec
                    CROSS JOIN identity.roles r
                    WHERE r.name = 'customer'
                      AND ec.user_id IS NOT NULL
                    ON CONFLICT DO NOTHING;

                    DELETE FROM identity.user_roles ur
                    USING identity.roles r
                    WHERE ur.role_id = r.id
                      AND r.name = 'seller_staff'
                      AND ur.user_id IN (SELECT ec.user_id FROM ordering.erp_customers ec WHERE ec.user_id IS NOT NULL)
                      AND ur.user_id NOT IN (
                          SELECT ur2.user_id FROM identity.user_roles ur2
                          JOIN identity.roles r2 ON r2.id = ur2.role_id
                          WHERE r2.name IN ('admin', 'seller_owner', 'support')
                      )
                      AND ur.user_id NOT IN (
                          SELECT sp.user_id FROM identity.staff_permissions sp WHERE sp.is_active = true
                      );

                    INSERT INTO identity.user_roles (user_id, role_id)
                    SELECT DISTINCT k.user_id, r.id
                    FROM workshop.kaarigars k
                    CROSS JOIN identity.roles r
                    WHERE r.name = 'kaarigar'
                      AND k.user_id IS NOT NULL
                    ON CONFLICT DO NOTHING;

                    DELETE FROM identity.user_roles ur
                    USING identity.roles r
                    WHERE ur.role_id = r.id
                      AND r.name IN ('customer', 'seller_staff')
                      AND ur.user_id IN (SELECT k.user_id FROM workshop.kaarigars k WHERE k.user_id IS NOT NULL)
                      AND ur.user_id NOT IN (SELECT ec.user_id FROM ordering.erp_customers ec WHERE ec.user_id IS NOT NULL)
                      AND ur.user_id NOT IN (
                          SELECT ur2.user_id FROM identity.user_roles ur2
                          JOIN identity.roles r2 ON r2.id = ur2.role_id
                          WHERE r2.name IN ('admin', 'seller_owner', 'support')
                      )
                      AND ur.user_id NOT IN (
                          SELECT sp.user_id FROM identity.staff_permissions sp WHERE sp.is_active = true
                      );
                    """;
                await cmd.ExecuteNonQueryAsync(ct);
                _ensured = true;
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }
        }
        finally
        {
            Gate.Release();
        }
    }
}
