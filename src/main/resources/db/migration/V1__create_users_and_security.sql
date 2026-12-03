-- =====================================================================
-- V1: Users and security
-- Tables: users, roles, permissions, user_roles, role_permissions,
--         refresh_tokens, addresses
--
-- Conventions (see docs/database/er-diagram.md):
--   * BIGINT ids from one sequence per table, INCREMENT BY 50 so that
--     Hibernate's pooled optimizer can hand out 50 ids per DB round trip
--     and batch inserts.
--   * Explicitly named constraints: pk_, fk_, uk_, ck_ ; indexes: idx_
--   * TIMESTAMPTZ for all timestamps, NOT NULL unless absence is meaningful.
-- =====================================================================

-- ---------------------------------------------------------------------
-- users
-- ---------------------------------------------------------------------
CREATE SEQUENCE users_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE users (
                       id            BIGINT       NOT NULL DEFAULT nextval('users_seq'),
                       email         VARCHAR(255) NOT NULL,
                       password_hash VARCHAR(255) NOT NULL,
                       first_name    VARCHAR(100) NOT NULL,
                       last_name     VARCHAR(100) NOT NULL,
                       phone         VARCHAR(30),
                       active        BOOLEAN      NOT NULL DEFAULT TRUE,
                       created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
                       updated_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
                       version       BIGINT       NOT NULL DEFAULT 0,

                       CONSTRAINT pk_users PRIMARY KEY (id),
                       CONSTRAINT uk_users_email UNIQUE (email),
    -- The application lowercases emails; the database guarantees it,
    -- so 'Abror@Mail.com' and 'abror@mail.com' can never be two accounts.
                       CONSTRAINT ck_users_email_lowercase CHECK (email = lower(email))
);
ALTER SEQUENCE users_seq OWNED BY users.id;

-- ---------------------------------------------------------------------
-- roles (reference data, seeded in V7)
-- ---------------------------------------------------------------------
CREATE SEQUENCE roles_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE roles (
                       id          BIGINT       NOT NULL DEFAULT nextval('roles_seq'),
                       name        VARCHAR(50)  NOT NULL,
                       description VARCHAR(255) NOT NULL,

                       CONSTRAINT pk_roles PRIMARY KEY (id),
                       CONSTRAINT uk_roles_name UNIQUE (name)
);
ALTER SEQUENCE roles_seq OWNED BY roles.id;

-- ---------------------------------------------------------------------
-- permissions (reference data, seeded in V7)
-- ---------------------------------------------------------------------
CREATE SEQUENCE permissions_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE permissions (
                             id          BIGINT       NOT NULL DEFAULT nextval('permissions_seq'),
                             name        VARCHAR(100) NOT NULL,
                             description VARCHAR(255) NOT NULL,

                             CONSTRAINT pk_permissions PRIMARY KEY (id),
                             CONSTRAINT uk_permissions_name UNIQUE (name)
);
ALTER SEQUENCE permissions_seq OWNED BY permissions.id;

-- ---------------------------------------------------------------------
-- user_roles: M:N users <-> roles. Composite PK = no duplicate assignment.
-- ---------------------------------------------------------------------
CREATE TABLE user_roles (
                            user_id BIGINT NOT NULL,
                            role_id BIGINT NOT NULL,

                            CONSTRAINT pk_user_roles PRIMARY KEY (user_id, role_id),
                            CONSTRAINT fk_user_roles_users FOREIGN KEY (user_id)
                                REFERENCES users (id) ON DELETE CASCADE,
                            CONSTRAINT fk_user_roles_roles FOREIGN KEY (role_id)
                                REFERENCES roles (id) ON DELETE CASCADE
);
-- The PK index (user_id, role_id) already serves lookups by user_id
-- (leftmost column). Lookups by role_id need their own index.
CREATE INDEX idx_user_roles_role_id ON user_roles (role_id);

-- ---------------------------------------------------------------------
-- role_permissions: M:N roles <-> permissions
-- ---------------------------------------------------------------------
CREATE TABLE role_permissions (
                                  role_id       BIGINT NOT NULL,
                                  permission_id BIGINT NOT NULL,

                                  CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, permission_id),
                                  CONSTRAINT fk_role_permissions_roles FOREIGN KEY (role_id)
                                      REFERENCES roles (id) ON DELETE CASCADE,
                                  CONSTRAINT fk_role_permissions_permissions FOREIGN KEY (permission_id)
                                      REFERENCES permissions (id) ON DELETE CASCADE
);
CREATE INDEX idx_role_permissions_permission_id ON role_permissions (permission_id);

-- ---------------------------------------------------------------------
-- refresh_tokens (details may be refined in Phase 5)
-- We store a HASH of the token, never the token itself.
-- ---------------------------------------------------------------------
CREATE SEQUENCE refresh_tokens_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE refresh_tokens (
                                id         BIGINT       NOT NULL DEFAULT nextval('refresh_tokens_seq'),
                                user_id    BIGINT       NOT NULL,
                                token_hash VARCHAR(255) NOT NULL,
                                family_id  UUID         NOT NULL,
                                expires_at TIMESTAMPTZ  NOT NULL,
                                revoked_at TIMESTAMPTZ,
                                created_at TIMESTAMPTZ  NOT NULL DEFAULT now(),

                                CONSTRAINT pk_refresh_tokens PRIMARY KEY (id),
                                CONSTRAINT uk_refresh_tokens_token_hash UNIQUE (token_hash),
                                CONSTRAINT fk_refresh_tokens_users FOREIGN KEY (user_id)
                                    REFERENCES users (id) ON DELETE CASCADE,
                                CONSTRAINT ck_refresh_tokens_expiry_after_creation CHECK (expires_at > created_at)
);
ALTER SEQUENCE refresh_tokens_seq OWNED BY refresh_tokens.id;
CREATE INDEX idx_refresh_tokens_user_id ON refresh_tokens (user_id);
CREATE INDEX idx_refresh_tokens_family_id ON refresh_tokens (family_id);

-- ---------------------------------------------------------------------
-- addresses
-- ---------------------------------------------------------------------
CREATE SEQUENCE addresses_seq START WITH 1 INCREMENT BY 50;

CREATE TABLE addresses (
                           id             BIGINT       NOT NULL DEFAULT nextval('addresses_seq'),
                           user_id        BIGINT       NOT NULL,
                           recipient_name VARCHAR(200) NOT NULL,
                           phone          VARCHAR(30)  NOT NULL,
                           line1          VARCHAR(255) NOT NULL,
                           line2          VARCHAR(255),
                           city           VARCHAR(100) NOT NULL,
                           region         VARCHAR(100),
                           postal_code    VARCHAR(20),
                           country_code   CHAR(2)      NOT NULL,
                           is_default     BOOLEAN      NOT NULL DEFAULT FALSE,
                           created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
                           updated_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),

                           CONSTRAINT pk_addresses PRIMARY KEY (id),
                           CONSTRAINT fk_addresses_users FOREIGN KEY (user_id)
                               REFERENCES users (id) ON DELETE CASCADE,
                           CONSTRAINT ck_addresses_country_code_format CHECK (country_code ~ '^[A-Z]{2}$')
    );
ALTER SEQUENCE addresses_seq OWNED BY addresses.id;
CREATE INDEX idx_addresses_user_id ON addresses (user_id);
-- Partial unique index: at most ONE default address per user.
-- Rows with is_default = false are not in the index at all.
CREATE UNIQUE INDEX uk_addresses_one_default_per_user
    ON addresses (user_id) WHERE is_default;
