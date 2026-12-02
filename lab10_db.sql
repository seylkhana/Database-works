CREATE TABLE accounts (
                          id SERIAL PRIMARY KEY,
                          name VARCHAR(100) NOT NULL,
                          balance DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE products (
                          id SERIAL PRIMARY KEY,
                          shop VARCHAR(100) NOT NULL,
                          product VARCHAR(100) NOT NULL,
                          price DECIMAL(10, 2) NOT NULL
);

INSERT INTO accounts (name, balance) VALUES
                                         ('Alice', 1000.00),
                                         ('Bob', 500.00),
                                         ('Wally', 750.00);

INSERT INTO products (shop, product, price) VALUES
                                                ('Joe''s Shop', 'Coke', 2.50),
                                                ('Joe''s Shop', 'Pepsi', 3.00);

BEGIN;

UPDATE accounts
SET balance = balance - 100.00
WHERE name = 'Alice';

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Bob';

COMMIT;
SELECT * FROM accounts;


--a)
--Alice: $900 Bob: $600
--b)A transaction ensures that both operations are completed together. This prevents money from being deducted without being transferred to another account.
--c)Alice's money could be deducted, but Bob might not receive it. This could cause data inconsistency.

--Task 2
BEGIN;

UPDATE accounts
SET balance = balance - 500.00
WHERE name = 'Alice';

SELECT * FROM accounts WHERE name = 'Alice';

ROLLBACK;

SELECT * FROM accounts WHERE name = 'Alice';

--$400
--$900
--c)In what situations would you use ROLLBACK in a real application?
--When a wrong value is entered.
--When an operation fails.
--When a bank transfer is cancelled.
--When an error occurs during multiple database operations.

--Task 3
BEGIN;

UPDATE accounts
SET balance = balance - 100.00
WHERE name = 'Alice';

SAVEPOINT my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Bob';

ROLLBACK TO my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Wally';

COMMIT;

SELECT * FROM accounts;

/*a) After COMMIT, what are the balances of Alice, Bob, and Wally?
- Alice: $800
- Bob: $600
- Wally: $850
b) Was Bob's account ever credited? Why or why not in the final state?

Yes, Bob was temporarily credited with $100. However, ROLLBACK TO my_savepoint undid the update to Bob. His balance remained $600 in the final state.

c) What is the advantage of using SAVEPOINT over starting a new transaction?

A savepoint allows us to undo only part of a transaction without cancelling all previous operations.

 */

--Task 4
--Terminal 1
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;

SELECT * FROM products
WHERE shop = 'Joe''s Shop';

-- Wait for Terminal 2

SELECT * FROM products
WHERE shop = 'Joe''s Shop';

COMMIT;

--Terminal 2
BEGIN;

DELETE FROM products
WHERE shop = 'Joe''s Shop';

INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Fanta', 3.50);

COMMIT;

--Scenario B — SERIALIZABLE
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;

SELECT * FROM products
WHERE shop = 'Joe''s Shop';

-- Wait for Terminal 2

SELECT * FROM products
WHERE shop = 'Joe''s Shop';

COMMIT;

/*a) In Scenario A, what data does Terminal 1 see before and after Terminal 2 commits?

Before commit, Terminal 1 sees Coke and Pepsi. After Terminal 2 commits, Terminal 1 sees Fanta.

b) In Scenario B, what data does Terminal 1 see?

Terminal 1 sees Coke and Pepsi in both queries, because SERIALIZABLE provides a consistent snapshot in this scenario.

c) Explain the difference in behavior between READ COMMITTED and SERIALIZABLE.
- READ COMMITTED sees committed changes made by other transactions between statements.
- SERIALIZABLE provides a consistent view of data and ensures that concurrent transactions behave as if they were executed one after another. Some transactions may need to be retried if PostgreSQL detects a serialization conflict.

 */
 --Task 5
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

SELECT MAX(price), MIN(price)
FROM products
WHERE shop = 'Joe''s Shop';

-- Wait for Terminal 2

SELECT MAX(price), MIN(price)
FROM products
WHERE shop = 'Joe''s Shop';

COMMIT;

BEGIN;

INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Sprite', 4.00);

COMMIT;

/*a) Does Terminal 1 see the new product inserted by Terminal 2?

No. In PostgreSQL, REPEATABLE READ keeps the same snapshot throughout the transaction. Terminal 1 does not see the newly inserted Sprite.

b) What is a phantom read?

A phantom read occurs when a repeated query returns a different set of rows because another transaction inserted, deleted, or changed rows matching the query condition.

c) Which isolation level prevents phantom reads?

REPEATABLE READ and SERIALIZABLE prevent phantom reads in PostgreSQL.

 */
 --Task 6
BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

SELECT * FROM products
WHERE shop = 'Joe''s Shop';

-- Wait for Terminal 2

SELECT * FROM products
WHERE shop = 'Joe''s Shop';

-- Wait for Terminal 2 to ROLLBACK

SELECT * FROM products
WHERE shop = 'Joe''s Shop';

COMMIT;

BEGIN;

UPDATE products
SET price = 99.99
WHERE product = 'Fanta';

-- Do not commit yet

ROLLBACK;

/*a) Did Terminal 1 see the price of 99.99? Why is this problematic?

No. PostgreSQL does not allow dirty reads. In databases that allow dirty reads, another transaction could see an uncommitted value that might later be rolled back.

b) What is a dirty read?

A dirty read occurs when one transaction reads data modified by another transaction that has not yet committed.

c) Why should READ UNCOMMITTED be avoided in most applications?

It may allow transactions to read incorrect or temporary data. This can lead to inconsistent results and incorrect decisions.

 */
--3. Independent Exercises

BEGIN;

UPDATE accounts
SET balance = balance - 200.00
WHERE name = 'Bob'
  AND balance >= 200.00
RETURNING id;

-- If the UPDATE returns one row, execute:

UPDATE accounts
SET balance = balance + 200.00
WHERE name = 'Wally';

COMMIT;
--Exercise 2
BEGIN;

INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Sprite', 4.00);

SAVEPOINT sp1;

UPDATE products
SET price = 5.00
WHERE product = 'Sprite';

SAVEPOINT sp2;

DELETE FROM products
WHERE product = 'Sprite';

ROLLBACK TO sp1;

COMMIT;

SELECT * FROM products
WHERE shop = 'Joe''s Shop';


--Exercise 3: Simultaneous withdrawals

CREATE TABLE bank_account (
    id SERIAL PRIMARY KEY,
    balance DECIMAL(10,2) NOT NULL
);

INSERT INTO bank_account (balance)
VALUES (500.00);

--Terminal 1:

BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;

SELECT balance FROM bank_account
WHERE id = 1
    FOR UPDATE;

UPDATE bank_account
SET balance = balance - 400
WHERE id = 1
  AND balance >= 400;

COMMIT;

--Terminal 2:

BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;

SELECT balance FROM bank_account
WHERE id = 1
    FOR UPDATE;

UPDATE bank_account
SET balance = balance - 400
WHERE id = 1
  AND balance >= 400;

COMMIT;

--Exercise 4: Sally and Joe — MAX less than MIN


CREATE TABLE sells (
    shop VARCHAR(100),
    product VARCHAR(100),
    price DECIMAL(10,2)
);

INSERT INTO sells VALUES
                      ('Joe''s Shop', 'Coke', 10.00),
                      ('Joe''s Shop', 'Pepsi', 20.00);

--Terminal 1 — Sally:

SELECT MAX(price)
FROM sells
WHERE shop = 'Joe''s Shop';

--Result: 20.00.

--Terminal 2 — Joe:

UPDATE sells
SET price = 30.00
WHERE product = 'Coke';

UPDATE sells
SET price = 40.00
WHERE product = 'Pepsi';

--Terminal 1 — Sally:

SELECT MIN(price)
FROM sells
WHERE shop = 'Joe''s Shop';

--Result: 30.00.

UPDATE sells SET price = 10.00
WHERE product = 'Coke';

UPDATE sells SET price = 20.00
WHERE product = 'Pepsi';

--Terminal 1 — Sally:

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

SELECT MAX(price)
FROM sells
WHERE shop = 'Joe''s Shop';

-- Wait for Joe

SELECT MIN(price)
FROM sells
WHERE shop = 'Joe''s Shop';

COMMIT;

--Terminal 2 — Joe:

BEGIN;

UPDATE sells
SET price = 30.00
WHERE product = 'Coke';

UPDATE sells
SET price = 40.00
WHERE product = 'Pepsi';

/*4. Questions for Self-Assessment

1. Explain each ACID property with a practical example.

Atomicity: All operations succeed or none. For example, a bank transfer must deduct and credit money together.

Consistency: The database remains valid. For example, an account balance must satisfy database constraints.

Isolation: Transactions do not interfere improperly. For example, two users cannot withdraw money in a way that causes an incorrect balance.

Durability: Committed changes are permanently saved, even if the system crashes.

2. What is the difference between COMMIT and ROLLBACK?

COMMIT saves transaction changes permanently. ROLLBACK cancels uncommitted changes and restores the previous state.

3. When would you use a SAVEPOINT instead of a full ROLLBACK?

I use SAVEPOINT when I need to undo only part of a transaction without cancelling all previous operations.

4. Compare and contrast the four SQL isolation levels.

READ UNCOMMITTED: Can theoretically read uncommitted changes, but PostgreSQL treats it as READ COMMITTED.

READ COMMITTED: Reads committed data. Each statement can see new committed changes.

REPEATABLE READ: Uses a consistent snapshot throughout the transaction.

SERIALIZABLE: Highest isolation level. Transactions behave as if they execute sequentially.

5. What is a dirty read and which isolation level allows it?

A dirty read occurs when a transaction reads data that another transaction has not committed yet. The SQL standard allows dirty reads under READ UNCOMMITTED, but PostgreSQL does not actually permit dirty reads.

6. What is a non-repeatable read? Give an example scenario.

A non-repeatable read occurs when a transaction reads the same row twice and gets different values because another transaction committed a change between the two reads.

For example, a user reads a balance of $500, another transaction changes it to $700 and commits, and the first user reads $700.

7. What is a phantom read? Which isolation levels prevent phantom reads?

A phantom read occurs when a repeated query returns a different set of rows because another transaction changes rows matching the query condition.

In PostgreSQL, REPEATABLE READ and SERIALIZABLE prevent phantom reads.

8. Why might you choose READ COMMITTED over SERIALIZABLE in a high-traffic application?

READ COMMITTED generally allows greater concurrency and fewer serialization failures. It can improve performance in high-traffic applications where strict serializable isolation is not required.

9. Explain how transactions help maintain database consistency during concurrent access.

Transactions control how concurrent operations interact. They help prevent incorrect updates, preserve data integrity, and ensure that operations are completed together. Locks and isolation levels help manage concurrent access.

10. What happens to uncommitted changes if the database system crashes?

Uncommitted changes are rolled back during recovery. Only committed transactions are preserved.