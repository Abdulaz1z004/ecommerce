-- =====================================================================
-- V6: Reviews and ratings
-- "Only customers who received the product may review it" is checked in
-- the service layer (needs a query across orders); the rules below are
-- the ones the database can guarantee on its own.
-- =====================================================================

CREATE SEQUENCE reviews_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE reviews (
                         id         BIGINT       NOT NULL DEFAULT nextval('reviews_seq'),
                         user_id    BIGINT       NOT NULL,
                         product_id BIGINT       NOT NULL,
                         rating     SMALLINT     NOT NULL,
                         title      VARCHAR(150),
                         comment    TEXT,
                         created_at TIMESTAMPTZ  NOT NULL DEFAULT now(),
                         updated_at TIMESTAMPTZ  NOT NULL DEFAULT now(),

                         CONSTRAINT pk_reviews PRIMARY KEY (id),
    -- One review per user per product - enforced even under concurrent requests.
    -- This index also serves "has user X reviewed product Y?".
                         CONSTRAINT uk_reviews_user_id_product_id UNIQUE (user_id, product_id),
                         CONSTRAINT fk_reviews_users FOREIGN KEY (user_id)
                             REFERENCES users (id) ON DELETE RESTRICT,
                         CONSTRAINT fk_reviews_products FOREIGN KEY (product_id)
                             REFERENCES products (id) ON DELETE RESTRICT,
                         CONSTRAINT ck_reviews_rating_range CHECK (rating BETWEEN 1 AND 5)
);
ALTER SEQUENCE reviews_seq OWNED BY reviews.id;
-- Serves "reviews of product X, newest first" (the public review list).
CREATE INDEX idx_reviews_product_id_created_at ON reviews (product_id, created_at DESC);
