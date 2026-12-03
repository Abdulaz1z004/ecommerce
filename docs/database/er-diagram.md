# Database ER Diagram

Notation: `||` exactly one · `o|` zero or one · `|{` one or many · `o{` zero or many.
Standard columns (`created_at`, `updated_at`, `version`) omitted for readability.

```mermaid
erDiagram
    %% ---------- Users & security ----------
    users ||--o{ user_roles : "has"
    roles ||--o{ user_roles : "granted via"
    roles ||--o{ role_permissions : "includes"
    permissions ||--o{ role_permissions : "granted via"
    users ||--o{ refresh_tokens : "owns"
    users ||--o{ addresses : "saves"
    users ||--o| carts : "has"
    users ||--o{ idempotency_keys : "sends"

    %% ---------- Catalog ----------
    categories |o--o{ categories : "parent of"
    categories ||--o{ products : "classifies"
    products ||--o{ product_images : "shown by"
    products ||--|| inventory : "stocked as"

    %% ---------- Cart ----------
    carts ||--o{ cart_items : "contains"
    products ||--o{ cart_items : "added as"

    %% ---------- Orders & payments ----------
    users ||--o{ orders : "places"
    orders ||--|{ order_items : "contains"
    products ||--o{ order_items : "sold as"
    orders ||--o{ payments : "paid by"
    payments ||--o{ payment_transactions : "logs"

    %% ---------- Reviews ----------
    users ||--o{ reviews : "writes"
    products ||--o{ reviews : "receives"

    users {
        bigint id PK
        varchar email UK
        varchar password_hash
        varchar first_name
        varchar last_name
        varchar phone
        boolean active
    }
    roles {
        bigint id PK
        varchar name UK
        varchar description
    }
    permissions {
        bigint id PK
        varchar name UK
        varchar description
    }
    user_roles {
        bigint user_id PK, FK
        bigint role_id PK, FK
    }
    role_permissions {
        bigint role_id PK, FK
        bigint permission_id PK, FK
    }
    refresh_tokens {
        bigint id PK
        bigint user_id FK
        varchar token_hash UK
        uuid family_id
        timestamptz expires_at
        timestamptz revoked_at
    }
    addresses {
        bigint id PK
        bigint user_id FK
        varchar recipient_name
        varchar line1
        varchar city
        char country_code
        boolean is_default
    }
    categories {
        bigint id PK
        bigint parent_id FK
        varchar name
        varchar slug UK
        boolean active
    }
    products {
        bigint id PK
        bigint category_id FK
        varchar sku UK
        varchar name
        varchar slug UK
        numeric price
        boolean active
        numeric rating_average
        int rating_count
    }
    product_images {
        bigint id PK
        bigint product_id FK
        varchar url
        int sort_order
    }
    inventory {
        bigint product_id PK, FK
        int available_quantity
    }
    carts {
        bigint id PK
        bigint user_id FK, UK
    }
    cart_items {
        bigint id PK
        bigint cart_id FK
        bigint product_id FK
        int quantity
    }
    orders {
        bigint id PK
        varchar order_number UK
        bigint user_id FK
        varchar status
        char currency
        numeric subtotal
        numeric shipping_fee
        numeric total
        varchar ship_line1
        varchar ship_city
        char ship_country_code
    }
    order_items {
        bigint id PK
        bigint order_id FK
        bigint product_id FK
        varchar product_sku
        varchar product_name
        numeric unit_price
        int quantity
        numeric line_total
    }
    payments {
        bigint id PK
        bigint order_id FK
        varchar status
        numeric amount
        char currency
        varchar provider
        varchar provider_payment_id UK
    }
    payment_transactions {
        bigint id PK
        bigint payment_id FK
        varchar type
        varchar status
        numeric amount
    }
    reviews {
        bigint id PK
        bigint user_id FK
        bigint product_id FK
        smallint rating
        varchar title
    }
    idempotency_keys {
        bigint id PK
        bigint user_id FK
        varchar idempotency_key
        varchar operation
        varchar request_hash
        int response_status
        jsonb response_body
    }
```

## Delete rules (summary)

| Rule | Tables |
|---|---|
| `ON DELETE CASCADE` (disposable children) | user_roles, role_permissions, refresh_tokens, addresses, carts, cart_items (from carts), product_images, inventory, idempotency_keys |
| `ON DELETE RESTRICT` (history / financial) | everything else |

Deliberately **no FK** from `orders` to `addresses` (orders store an address snapshot) and from `reviews` to `orders` (purchase is verified in the service layer).