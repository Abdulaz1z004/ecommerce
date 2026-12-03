-- =====================================================================
-- V7: Reference data - roles and permissions
-- Endpoints will check PERMISSIONS, not role names (Phase 5).
-- The list may be refined in Phase 5 - via a NEW migration, never by
-- editing this file once it has been applied.
--
-- No admin USER is seeded here: a password hash in Git would be a secret
-- in version control. The first admin is created from environment
-- configuration in Phase 4/5.
-- =====================================================================

INSERT INTO roles (name, description) VALUES
                                          ('CUSTOMER', 'Registered shopper: manages own profile, cart, orders and reviews'),
                                          ('ADMIN',    'Store operator: manages catalog, inventory, orders and users');

INSERT INTO permissions (name, description) VALUES
                                                -- Customer capabilities (always scoped to the user's OWN data in services)
                                                ('CART_MANAGE',      'Manage own shopping cart'),
                                                ('ORDER_CREATE',     'Place and cancel own orders'),
                                                ('REVIEW_WRITE',     'Create, update and delete own reviews'),
                                                -- Administrative capabilities
                                                ('CATEGORY_WRITE',   'Create, update and deactivate categories'),
                                                ('PRODUCT_WRITE',    'Create, update and deactivate products and images'),
                                                ('INVENTORY_MANAGE', 'Adjust product stock levels'),
                                                ('ORDER_READ_ALL',   'View orders of all customers'),
                                                ('ORDER_MANAGE',     'Change order status (ship, deliver)'),
                                                ('PAYMENT_REFUND',   'Refund payments'),
                                                ('USER_READ_ALL',    'View all user accounts'),
                                                ('USER_MANAGE',      'Activate, deactivate users and assign roles');

-- CUSTOMER: customer capabilities only
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
         JOIN permissions p ON p.name IN ('CART_MANAGE', 'ORDER_CREATE', 'REVIEW_WRITE')
WHERE r.name = 'CUSTOMER';

-- ADMIN: every permission
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
         CROSS JOIN permissions p
WHERE r.name = 'ADMIN';
