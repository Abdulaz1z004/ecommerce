-- =====================================================================
-- V4: Orders
-- Tables: orders, order_items, idempotency_keys
-- Orders are financial records: never deleted (FKs use RESTRICT) and
-- they store SNAPSHOTS (address, product name, unit price) so that later
-- changes to addresses or products never rewrite order history.
-- =====================================================================

-- ---------------------------------------------------------------------
-- orders
-- ---------------------------------------------------------------------
CREATE SEQUENCE orders_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE orders (
                        id                  BIGINT        NOT NULL DEFAULT nextval('orders_seq'),
    -- Public, non-sequential identifier shown to customers (e.g. ORD-7KQ2-M9XA).
                        order_number        VARCHAR(30)   NOT NULL,
                        user_id             BIGINT        NOT NULL,
                        status              VARCHAR(30)   NOT NULL,
                        currency            CHAR(3)       NOT NULL,
                        subtotal            NUMERIC(19,2) NOT NULL,
                        shipping_fee        NUMERIC(19,2) NOT NULL DEFAULT 0,
                        total               NUMERIC(19,2) NOT NULL,

    -- Shipping address snapshot (copied from addresses at checkout)
                        ship_recipient_name VARCHAR(200)  NOT NULL,
                        ship_phone          VARCHAR(30)   NOT NULL,
                        ship_line1          VARCHAR(255)  NOT NULL,
                        ship_line2          VARCHAR(255),
                        ship_city           VARCHAR(100)  NOT NULL,
                        ship_region         VARCHAR(100),
                        ship_postal_code    VARCHAR(20),
                        ship_country_code   CHAR(2)       NOT NULL,

                        cancelled_at        TIMESTAMPTZ,
                        created_at          TIMESTAMPTZ   NOT NULL DEFAULT now(),
                        updated_at          TIMESTAMPTZ   NOT NULL DEFAULT now(),
                        version             BIGINT        NOT NULL DEFAULT 0,

                        CONSTRAINT pk_orders PRIMARY KEY (id),
                        CONSTRAINT uk_orders_order_number UNIQUE (order_number),
                        CONSTRAINT fk_orders_users FOREIGN KEY (user_id)
                            REFERENCES users (id) ON DELETE RESTRICT,
                        CONSTRAINT ck_orders_status CHECK (status IN
                                                           ('PENDING_PAYMENT', 'PAID', 'SHIPPED', 'DELIVERED', 'CANCELLED')),
                        CONSTRAINT ck_orders_currency_format CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT ck_orders_ship_country_code_format CHECK (ship_country_code ~ '^[A-Z]{2}$'),
    CONSTRAINT ck_orders_amounts_non_negative CHECK (subtotal >= 0 AND shipping_fee >= 0),
    -- The stored total can never disagree with its parts.
    CONSTRAINT ck_orders_total_consistent CHECK (total = subtotal + shipping_fee),
    -- cancelled_at is set if and only if the order is cancelled.
    CONSTRAINT ck_orders_cancelled_at_consistent CHECK
        ((status = 'CANCELLED') = (cancelled_at IS NOT NULL))
);
ALTER SEQUENCE orders_seq OWNED BY orders.id;
-- Serves "my order history, newest first" with one index scan.
CREATE INDEX idx_orders_user_id_created_at ON orders (user_id, created_at DESC);

-- ---------------------------------------------------------------------
-- order_items (immutable after creation: no updated_at)
-- ---------------------------------------------------------------------
CREATE SEQUENCE order_items_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE order_items (
                             id           BIGINT        NOT NULL DEFAULT nextval('order_items_seq'),
                             order_id     BIGINT        NOT NULL,
                             product_id   BIGINT        NOT NULL,
                             product_sku  VARCHAR(64)   NOT NULL,
                             product_name VARCHAR(200)  NOT NULL,
                             unit_price   NUMERIC(19,2) NOT NULL,
                             quantity     INTEGER       NOT NULL,
                             line_total   NUMERIC(19,2) NOT NULL,

                             CONSTRAINT pk_order_items PRIMARY KEY (id),
                             CONSTRAINT fk_order_items_orders FOREIGN KEY (order_id)
                                 REFERENCES orders (id) ON DELETE RESTRICT,
                             CONSTRAINT fk_order_items_products FOREIGN KEY (product_id)
                                 REFERENCES products (id) ON DELETE RESTRICT,
                             CONSTRAINT ck_order_items_quantity_positive CHECK (quantity > 0),
                             CONSTRAINT ck_order_items_unit_price_non_negative CHECK (unit_price >= 0),
                             CONSTRAINT ck_order_items_line_total_consistent CHECK (line_total = unit_price * quantity)
);
ALTER SEQUENCE order_items_seq OWNED BY order_items.id;
CREATE INDEX idx_order_items_order_id ON order_items (order_id);
CREATE INDEX idx_order_items_product_id ON order_items (product_id);

-- ---------------------------------------------------------------------
-- idempotency_keys (details finalized in Phase 8)
-- A retried "place order" request with the same key returns the stored
-- response instead of creating a second order.
-- ---------------------------------------------------------------------
CREATE SEQUENCE idempotency_keys_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE idempotency_keys (
                                  id              BIGINT       NOT NULL DEFAULT nextval('idempotency_keys_seq'),
                                  user_id         BIGINT       NOT NULL,
                                  idempotency_key VARCHAR(255) NOT NULL,
                                  operation       VARCHAR(50)  NOT NULL,
                                  request_hash    VARCHAR(64)  NOT NULL,
                                  response_status INTEGER,
                                  response_body   JSONB,
                                  created_at      TIMESTAMPTZ  NOT NULL DEFAULT now(),
                                  expires_at      TIMESTAMPTZ  NOT NULL,

                                  CONSTRAINT pk_idempotency_keys PRIMARY KEY (id),
                                  CONSTRAINT uk_idempotency_keys_user_operation_key UNIQUE (user_id, operation, idempotency_key),
                                  CONSTRAINT fk_idempotency_keys_users FOREIGN KEY (user_id)
                                      REFERENCES users (id) ON DELETE CASCADE,
                                  CONSTRAINT ck_idempotency_keys_response_status_range CHECK
                                      (response_status IS NULL OR response_status BETWEEN 100 AND 599)
);
ALTER SEQUENCE idempotency_keys_seq OWNED BY idempotency_keys.id;
-- Serves the cleanup job: "delete keys where expires_at < now()".
CREATE INDEX idx_idempotency_keys_expires_at ON idempotency_keys (expires_at);
