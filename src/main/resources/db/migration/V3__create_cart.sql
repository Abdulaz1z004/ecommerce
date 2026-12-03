-- =====================================================================
-- V3: Shopping cart
-- Tables: carts, cart_items
-- Carts never store prices: totals are computed from current product
-- prices every time the cart is read.
-- =====================================================================

-- ---------------------------------------------------------------------
-- carts: at most one cart per user (created on first "add to cart")
-- ---------------------------------------------------------------------
CREATE SEQUENCE carts_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE carts (
                       id         BIGINT      NOT NULL DEFAULT nextval('carts_seq'),
                       user_id    BIGINT      NOT NULL,
                       created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                       updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                       version    BIGINT      NOT NULL DEFAULT 0,

                       CONSTRAINT pk_carts PRIMARY KEY (id),
    -- UNIQUE also creates the index used for "find cart by user".
                       CONSTRAINT uk_carts_user_id UNIQUE (user_id),
                       CONSTRAINT fk_carts_users FOREIGN KEY (user_id)
                           REFERENCES users (id) ON DELETE CASCADE
);
ALTER SEQUENCE carts_seq OWNED BY carts.id;

-- ---------------------------------------------------------------------
-- cart_items
-- ---------------------------------------------------------------------
CREATE SEQUENCE cart_items_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE cart_items (
                            id         BIGINT      NOT NULL DEFAULT nextval('cart_items_seq'),
                            cart_id    BIGINT      NOT NULL,
                            product_id BIGINT      NOT NULL,
                            quantity   INTEGER     NOT NULL,
                            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                            updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

                            CONSTRAINT pk_cart_items PRIMARY KEY (id),
    -- Same product twice = increase quantity, never a second row.
    -- This index also serves "items of cart X" (cart_id is leftmost).
                            CONSTRAINT uk_cart_items_cart_id_product_id UNIQUE (cart_id, product_id),
                            CONSTRAINT fk_cart_items_carts FOREIGN KEY (cart_id)
                                REFERENCES carts (id) ON DELETE CASCADE,
                            CONSTRAINT fk_cart_items_products FOREIGN KEY (product_id)
                                REFERENCES products (id) ON DELETE RESTRICT,
                            CONSTRAINT ck_cart_items_quantity_positive CHECK (quantity > 0)
);
ALTER SEQUENCE cart_items_seq OWNED BY cart_items.id;
CREATE INDEX idx_cart_items_product_id ON cart_items (product_id);
