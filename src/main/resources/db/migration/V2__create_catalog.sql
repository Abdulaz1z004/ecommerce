-- =====================================================================
-- V2: Catalog
-- Tables: categories, products, product_images, inventory
-- =====================================================================

-- ---------------------------------------------------------------------
-- categories (self-referencing tree; soft delete via "active")
-- ---------------------------------------------------------------------
CREATE SEQUENCE categories_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE categories (
                            id          BIGINT       NOT NULL DEFAULT nextval('categories_seq'),
                            parent_id   BIGINT,
                            name        VARCHAR(100) NOT NULL,
                            slug        VARCHAR(120) NOT NULL,
                            description TEXT,
                            active      BOOLEAN      NOT NULL DEFAULT TRUE,
                            created_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
                            updated_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),

                            CONSTRAINT pk_categories PRIMARY KEY (id),
                            CONSTRAINT uk_categories_slug UNIQUE (slug),
    -- RESTRICT: a category with subcategories cannot be deleted.
                            CONSTRAINT fk_categories_parent FOREIGN KEY (parent_id)
                                REFERENCES categories (id) ON DELETE RESTRICT,
    -- Prevents the trivial cycle (a category being its own parent).
    -- Deeper cycles (A -> B -> A) are prevented in the service layer.
                            CONSTRAINT ck_categories_not_own_parent CHECK (parent_id IS NULL OR parent_id <> id),
                            CONSTRAINT ck_categories_slug_format CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$')
    );
ALTER SEQUENCE categories_seq OWNED BY categories.id;
CREATE INDEX idx_categories_parent_id ON categories (parent_id);

-- ---------------------------------------------------------------------
-- products (soft delete via "active")
-- rating_average / rating_count are a DELIBERATE denormalization:
-- they are recalculated in the same transaction as every review change
-- (Phase 10), so product lists can show and sort by rating without
-- aggregating the reviews table on every request.
-- ---------------------------------------------------------------------
CREATE SEQUENCE products_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE products (
                          id             BIGINT        NOT NULL DEFAULT nextval('products_seq'),
                          category_id    BIGINT        NOT NULL,
                          sku            VARCHAR(64)   NOT NULL,
                          name           VARCHAR(200)  NOT NULL,
                          slug           VARCHAR(220)  NOT NULL,
                          description    TEXT,
                          price          NUMERIC(19,2) NOT NULL,
                          active         BOOLEAN       NOT NULL DEFAULT TRUE,
                          rating_average NUMERIC(3,2)  NOT NULL DEFAULT 0,
                          rating_count   INTEGER       NOT NULL DEFAULT 0,
                          created_at     TIMESTAMPTZ   NOT NULL DEFAULT now(),
                          updated_at     TIMESTAMPTZ   NOT NULL DEFAULT now(),
                          version        BIGINT        NOT NULL DEFAULT 0,

                          CONSTRAINT pk_products PRIMARY KEY (id),
                          CONSTRAINT uk_products_sku UNIQUE (sku),
                          CONSTRAINT uk_products_slug UNIQUE (slug),
                          CONSTRAINT fk_products_categories FOREIGN KEY (category_id)
                              REFERENCES categories (id) ON DELETE RESTRICT,
                          CONSTRAINT ck_products_price_non_negative CHECK (price >= 0),
                          CONSTRAINT ck_products_rating_average_range CHECK (rating_average BETWEEN 0 AND 5),
                          CONSTRAINT ck_products_rating_count_non_negative CHECK (rating_count >= 0),
                          CONSTRAINT ck_products_slug_format CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$')
    );
ALTER SEQUENCE products_seq OWNED BY products.id;
CREATE INDEX idx_products_category_id ON products (category_id);
-- Search / filter / sort indexes are added in Phase 6 and 13, based on
-- the real queries and their EXPLAIN plans - not guessed up front.

-- ---------------------------------------------------------------------
-- product_images (we store URLs; files live in object storage)
-- ---------------------------------------------------------------------
CREATE SEQUENCE product_images_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE product_images (
                                id         BIGINT        NOT NULL DEFAULT nextval('product_images_seq'),
                                product_id BIGINT        NOT NULL,
                                url        VARCHAR(2048) NOT NULL,
                                alt_text   VARCHAR(255),
                                sort_order INTEGER       NOT NULL DEFAULT 0,
                                created_at TIMESTAMPTZ   NOT NULL DEFAULT now(),

                                CONSTRAINT pk_product_images PRIMARY KEY (id),
                                CONSTRAINT fk_product_images_products FOREIGN KEY (product_id)
                                    REFERENCES products (id) ON DELETE CASCADE,
                                CONSTRAINT ck_product_images_sort_order_non_negative CHECK (sort_order >= 0)
);
ALTER SEQUENCE product_images_seq OWNED BY product_images.id;
-- Composite index: serves "images of product X in display order".
CREATE INDEX idx_product_images_product_id_sort_order ON product_images (product_id, sort_order);

-- ---------------------------------------------------------------------
-- inventory: 1:1 with products via SHARED primary key.
-- product_id is both PK and FK, so two stock rows per product are impossible.
-- ---------------------------------------------------------------------
CREATE TABLE inventory (
                           product_id         BIGINT      NOT NULL,
                           available_quantity INTEGER     NOT NULL DEFAULT 0,
                           updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
                           version            BIGINT      NOT NULL DEFAULT 0,

                           CONSTRAINT pk_inventory PRIMARY KEY (product_id),
                           CONSTRAINT fk_inventory_products FOREIGN KEY (product_id)
                               REFERENCES products (id) ON DELETE CASCADE,
    -- Last line of defense against overselling: even with a bug or a race
    -- condition in Java, PostgreSQL refuses to let stock go below zero.
                           CONSTRAINT ck_inventory_available_non_negative CHECK (available_quantity >= 0)
);
