INSERT INTO customers (full_name, email, city) VALUES
('Aarav Mehta', 'aarav@example.com', 'Mumbai'),
('Riya Sharma', 'riya@example.com', 'Delhi'),
('Kabir Singh', 'kabir@example.com', 'Bangalore'),
('Ananya Patel', 'ananya@example.com', 'Pune');

INSERT INTO products (product_name, category, price) VALUES
('Laptop Pro 14', 'Electronics', 1200.00),
('Wireless Mouse', 'Electronics', 25.00),
('Office Chair', 'Furniture', 180.00),
('Water Bottle', 'Lifestyle', 15.00);

INSERT INTO orders (customer_id, order_date, status) VALUES
(1, '2026-01-10', 'DELIVERED'),
(2, '2026-01-12', 'DELIVERED'),
(1, '2026-01-20', 'PENDING'),
(3, '2026-02-05', 'DELIVERED'),
(4, '2026-02-10', 'CANCELLED');

INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES
(1, 1, 1, 1200.00),
(1, 2, 2, 25.00),
(2, 3, 1, 180.00),
(3, 4, 3, 15.00),
(4, 2, 1, 25.00),
(4, 4, 2, 15.00),
(5, 1, 1, 1200.00);

INSERT INTO payments (order_id, payment_date, amount, payment_method) VALUES
(1, '2026-01-10', 1250.00, 'CARD'),
(2, '2026-01-12', 180.00, 'UPI'),
(4, '2026-02-05', 55.00, 'CARD');
