# Unit Test Development Rules

## Rules for Creating Unit Tests
1. Each unit test must be atomic (must not depend on another unit test).
2. Unit tests must be runnable in any order.
3. All unit tests must operate only on business keys (so they do not depend on the environment where they run).
4. Each unit test must prepare the data required for its own execution.
5. When preparing data, unit tests must account for existing data. Do not create data if it already exists.
6. Data preparation code must be atomic and reusable. To do this, we create/use helper functions from the `lib` folder.
7. Data preparation must be performed only with SQL commands. Do not load data from CSV, JSON, etc.
8. Unit test names must follow the template `test__{short_test_annotation}.sql`. The short annotation must follow the format `when_{condition}_then_{result}.sql`. Example test name: `test__when_update_quality_for_aged_brie_then_quality_increases.sql`
9. If there is no explicit test scenario, write what the unit test validates in the unit test `description`.
10. For each function/procedure, create a folder named after the function and place unit tests for that function inside it.
11. Create a separate unit test file for each function test scenario.

    **Example:** `update_quality/test__when_update_quality_for_aged_brie_then_quality_increases.sql`, `update_quality/test__when_update_quality_for_any_item_then_quality_never_exceeds_50.sql`.

12. A unit test structure must include the following required elements:
    - `begin` - start of the transaction for isolation;
    - `plan(N)` - declaration of the number of tests;
    - A comment with the test description (preconditions, expected results);
    - "Data Preparation" block - contains helper functions and queries to prepare data required for the test;
    - "Test Execution" block - calls pgTAP functions for testing (for example, `is()`, `lives_ok()`, etc.);
    - "Test Completion" block with function calls:
      - `finish()` - completes testing;
      - `rollback` - rolls back changes.
13. Do not use `commit` in unit tests; for recurring test data, create temporary tables (`temp table`);
14. To improve code readability, if a long query is passed into a pgTAP function, you may use the `prepare` construct:

    **Example:**
	```
	prepare
	fooplan
	as
		select count(*) from (select da.* from public.table da limit 5) iv;

	select results_eq(
		'fooplan',
		array[5]::bigint[],
		'TS-001: The World is not enough!');
	```
15. Add descriptive messages to assertions:

    Bad: `select ok(result);`

    Good: `select ok(result, 'Email must be valid after normalization');`

16. To improve unit test performance:
    - Minimize the number of `insert`/`update` operations;
    - Use `generate_series()` for bulk data;
    - Avoid unnecessary queries to system catalogs.

17. Pass variables required by pgTAP functions from the data preparation block using `perform set_config`:
    - Variable names must follow the template `test.<variable_name>`, for example, `test.l_order_id`;
    - Always set the `is_local` function parameter to `true` (effective within the current transaction).

18. Each test scenario within a single file must contain a code: `TS-001`, `TS-002`, etc.
Numbering is not continuous across files - each new file starts with `TS-001`.

## Rules for creating helper functions for unit tests
1. All reusable functions are created and stored in the `lib` folder.
2. Helper function names must follow the pattern `u_{helper function name}.sql`
3. Do not use the word `test` in object names in `lib`.
4. If a new parameter needs to be added to an existing helper function, it is recommended to create a new (overload) function.
If tests will only use a function with an updated parameter list, you can modify the existing function and change the calls to this function in all tests.