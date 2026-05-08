# test_sql.py
import os
import pytest
import psycopg2
from dotenv import load_dotenv

load_dotenv()

@pytest.fixture(scope="session")
def cur():
    conn = psycopg2.connect(os.getenv("DB_URL"))
    cur = conn.cursor()
    yield cur
    cur.close()
    conn.close()


def test_all_five_tables_accessible(cur):
    cur.execute("""
        SELECT
            (SELECT COUNT(*) FROM ecommerce.orders),
            (SELECT COUNT(*) FROM ecommerce.customers),
            (SELECT COUNT(*) FROM ecommerce.products),
            (SELECT COUNT(*) FROM ecommerce.sellers),
            (SELECT COUNT(*) FROM ecommerce.reviews)
    """)
    result = cur.fetchone()
    assert all(v > 0 for v in result), f"One or more tables is empty: {result}"


def test_join_orders_and_reviews(cur):
    cur.execute("""
        SELECT COUNT(*)
        FROM ecommerce.orders o
        LEFT JOIN ecommerce.reviews r ON o.order_id = r.order_id
    """)
    count = cur.fetchone()[0]
    assert count > 0, "Join returned no rows"


def test_aggregation_by_seller_and_category(cur):
    cur.execute("""
        SELECT
            s.store_name,
            p.category,
            ROUND(SUM(o.total_amount)::numeric, 2)  AS total_revenue,
            ROUND(AVG(o.total_amount)::numeric, 2)  AS avg_order_value
        FROM ecommerce.orders o
        JOIN ecommerce.sellers  s ON o.seller_id  = s.seller_id
        JOIN ecommerce.products p ON o.product_id = p.product_id
        GROUP BY s.store_name, p.category
        ORDER BY s.store_name, p.category
    """)
    results = cur.fetchall()
    assert len(results) > 0, "Aggregation returned no rows"
    assert all(row[2] is not None for row in results), "total_revenue has nulls"
    assert all(row[3] is not None for row in results), "avg_order_value has nulls"


def test_cte_and_window_function(cur):
    cur.execute("""
        WITH customer_spend AS (
            SELECT
                c.customer_id,
                c.segment,
                SUM(o.total_amount) AS total_spend,
                RANK() OVER (
                    PARTITION BY c.segment
                    ORDER BY SUM(o.total_amount) DESC
                ) AS spend_rank_within_segment
            FROM ecommerce.customers c
            JOIN ecommerce.orders o ON c.customer_id = o.customer_id
            GROUP BY c.customer_id, c.segment
        )
        SELECT COUNT(*) FROM customer_spend WHERE spend_rank_within_segment = 1
    """)
    count = cur.fetchone()[0]
    assert count > 0, "No rank-1 rows returned from window function"


def test_full_five_table_join_returns_rows(cur):
    cur.execute("""
        SELECT COUNT(*)
        FROM ecommerce.orders o
        LEFT JOIN ecommerce.customers c ON o.customer_id = c.customer_id
        LEFT JOIN ecommerce.products  p ON o.product_id  = p.product_id
        LEFT JOIN ecommerce.sellers   s ON o.seller_id   = s.seller_id
        LEFT JOIN ecommerce.reviews   r ON o.order_id    = r.order_id
    """)
    count = cur.fetchone()[0]
    assert count > 0, "Full five-table join returned no rows"