# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# jsonschema - white-box tests for the arrays topic.
# Spliced into jsonschema_test.j via include - run with:
#   jennifer test src/jsonschema_test.j

func testSuiteItems() {
    assertSuite("items.json");
}

func testSuitePrefixItems() {
    assertSuite("prefixItems.json");
}

func testSuiteContains() {
    assertSuite("contains.json");
}

func testSuiteMinContains() {
    assertSuite("minContains.json");
}

func testSuiteMaxContains() {
    assertSuite("maxContains.json");
}

func testSuiteMinItems() {
    assertSuite("minItems.json");
}

func testSuiteMaxItems() {
    assertSuite("maxItems.json");
}

func testSuiteUniqueItems() {
    assertSuite("uniqueItems.json");
}

func testSuiteUnevaluatedItems() {
    assertSuite("unevaluatedItems.json");
}

func testItemsAfterAShortArray() {
    def s as Schema init compile(json.decode('{"prefixItems": [true, true, true],' +
        ' "items": false}'));
    testing.assertTrue(isValid($s, json.decode("[1]")));
    testing.assertFalse(isValid($s, json.decode("[1, 2, 3, 4]")));
}

func testContainsReportsItsBound() {
    def s as Schema init compile(json.decode('{"contains": {"type": "string"}, "minContains": 2}'));
    testing.assertEqual(validate($s, json.decode('["a", 1]')).errors[0].keyword, "minContains");
}

func testUniqueItemsNamesThePair() {
    def s as Schema init compile(json.decode('{"uniqueItems": true}'));
    testing.assertEqual(
        validate($s, json.decode("[1, 2, 1.0]")).errors[0].message,
        "items 0 and 2 are equal");
}

func testUniqueItemsGroupsEqualValues() {
    def s as Schema init compile(json.decode('{"uniqueItems": true}'));
    testing.assertFalse(isValid($s, json.decode('[{"a": 1, "b": [2]}, {"b": [2.0], "a": 1.0}]')));
    testing.assertTrue(isValid($s, json.decode('[0, false, "0", null, [], {}]')));
    testing.assertEqual(
        sameKey(json.decode('{"b": 1, "a": 2}')),
        sameKey(json.decode('{"a": 2.0, "b": 1}')));
    def big as list of string init [];
    for (def i in 0..5000) {
        $big[] = convert.toString($i);
    }
    testing.assertTrue(isValid($s, json.decode("[" + strings.join($big, ",") + "]")));
}

func testItemAnnotationsStayWithTheItem() {
    def s as Schema init compile(json.decode('{"prefixItems": [{"contains": true}],' +
        ' "unevaluatedItems": false}'));
    testing.assertFalse(isValid($s, json.decode("[[1, 1], 2]")));
    testing.assertFalse(validate($s, json.decode("[[1, 1], 2]")).valid);
    testing.assertTrue(isValid($s, json.decode("[[1, 1]]")));
}

func testUniqueItemsKeysIntegersExactly() {
    testing.assertNotEqual(
        sameKey(json.decode("4611686018427387904")),
        sameKey(json.decode("4611686018427387905")));
    testing.assertEqual(sameKey(json.decode("3")), sameKey(json.decode("3.0")));
    testing.assertEqual(sameKey(json.decode("-0.0")), sameKey(json.decode("0")));
    def s as Schema init compile(json.decode('{"uniqueItems": true}'));
    testing.assertTrue(isValid($s, json.decode("[9007199254740993, 9007199254740992.0]")));
    testing.assertFalse(isValid($s, json.decode("[1e2, 100]")));
    testing.assertFalse(isValid($s, json.decode("[1e19, 10000000000000000000]")));
    testing.assertFalse(isValid($s, json.decode("[-1e20, -100000000000000000000]")));
    testing.assertTrue(isValid($s, json.decode("[1e19, 1e20, 10000000000000000001]")));
    # the float nearest 1e23 is this integer, not 10^23
    testing.assertEqual(sameKey(json.decode("1e23")), "n99999999999999991611392");
    testing.assertEqual(sameKey(json.decode("-1e300"))[..8], "n-100000");
    testing.assertTrue(isValid($s, json.decode("[0.1, 0.30000000000000004, 0.3]")));
    def big as list of string init [];
    for (def i in 0..5000) {
        $big[] = convert.toString(4611686018427387904 + $i);
    }
    testing.assertTrue(isValid($s, json.decode("[" + strings.join($big, ",") + "]")));
}
