-- =====================================================================
-- V5: Payments (simulated provider)
-- Tables: payments, payment_transactions
-- =====================================================================

-- ---------------------------------------------------------------------
-- payments: one row per payment ATTEMPT for an order
-- (a failed attempt followed by a successful one = two rows)
-- ---------------------------------------------------------------------
CREATE SEQUENCE payments_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE payments (
                          id                  BIGINT        NOT NULL DEFAULT nextval('payments_seq'),
                          order_id            BIGINT        NOT NULL,
                          status              VARCHAR(30)   NOT NULL,
                          amount              NUMERIC(19,2) NOT NULL,
                          currency            CHAR(3)       NOT NULL,
                          provider            VARCHAR(30)   NOT NULL DEFAULT 'SIMULATED',
                          provider_payment_id VARCHAR(100),
                          failure_reason      VARCHAR(255),
                          created_at          TIMESTAMPTZ   NOT NULL DEFAULT now(),
                          updated_at          TIMESTAMPTZ   NOT NULL DEFAULT now(),
                          version             BIGINT        NOT NULL DEFAULT 0,

                          CONSTRAINT pk_payments PRIMARY KEY (id),
    -- UNIQUE on a nullable column: many NULLs are allowed, but a provider
    -- reference can never be recorded twice.
                          CONSTRAINT uk_payments_provider_payment_id UNIQUE (provider_payment_id),
                          CONSTRAINT fk_payments_orders FOREIGN KEY (order_id)
                              REFERENCES orders (id) ON DELETE RESTRICT,
                          CONSTRAINT ck_payments_status CHECK (status IN
                                                               ('PENDING', 'SUCCEEDED', 'FAILED', 'REFUNDED')),
                          CONSTRAINT ck_payments_amount_positive CHECK (amount > 0),
                          CONSTRAINT ck_payments_currency_format CHECK (currency ~ '^[A-Z]{3}$')
    );
ALTER SEQUENCE payments_seq OWNED BY payments.id;
CREATE INDEX idx_payments_order_id ON payments (order_id);
-- Partial unique index: an order can be successfully paid only ONCE,
-- even if two payment confirmations arrive at the same moment.
CREATE UNIQUE INDEX uk_payments_one_succeeded_per_order
    ON payments (order_id) WHERE status = 'SUCCEEDED';

-- ---------------------------------------------------------------------
-- payment_transactions: append-only audit log (never updated)
-- ---------------------------------------------------------------------
CREATE SEQUENCE payment_transactions_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE payment_transactions (
                                      id                 BIGINT        NOT NULL DEFAULT nextval('payment_transactions_seq'),
                                      payment_id         BIGINT        NOT NULL,
                                      type               VARCHAR(30)   NOT NULL,
                                      status             VARCHAR(30)   NOT NULL,
                                      amount             NUMERIC(19,2) NOT NULL,
                                      provider_reference VARCHAR(100),
                                      message            VARCHAR(500),
                                      created_at         TIMESTAMPTZ   NOT NULL DEFAULT now(),

                                      CONSTRAINT pk_payment_transactions PRIMARY KEY (id),
                                      CONSTRAINT fk_payment_transactions_payments FOREIGN KEY (payment_id)
                                          REFERENCES payments (id) ON DELETE RESTRICT,
                                      CONSTRAINT ck_payment_transactions_type CHECK (type IN ('CHARGE', 'REFUND')),
                                      CONSTRAINT ck_payment_transactions_status CHECK (status IN ('SUCCEEDED', 'FAILED')),
                                      CONSTRAINT ck_payment_transactions_amount_positive CHECK (amount > 0)
);
ALTER SEQUENCE payment_transactions_seq OWNED BY payment_transactions.id;
CREATE INDEX idx_payment_transactions_payment_id ON payment_transactions (payment_id);
