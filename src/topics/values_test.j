# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# jsonschema - white-box tests for the values topic.
# Spliced into jsonschema_test.j via include - run with:
#   jennifer test src/jsonschema_test.j

func testSuiteType() {
    assertSuite("type.json");
}

func testSuiteEnum() {
    assertSuite("enum.json");
}

func testSuiteConst() {
    assertSuite("const.json");
}

func testSuiteMinimum() {
    assertSuite("minimum.json");
}

func testSuiteMaximum() {
    assertSuite("maximum.json");
}

func testSuiteExclusiveMinimum() {
    assertSuite("exclusiveMinimum.json");
}

func testSuiteExclusiveMaximum() {
    assertSuite("exclusiveMaximum.json");
}

func testSuiteMultipleOf() {
    assertSuite("multipleOf.json");
}

func testSuiteMinLength() {
    assertSuite("minLength.json");
}

func testSuiteMaxLength() {
    assertSuite("maxLength.json");
}

func testSuitePattern() {
    assertSuite("pattern.json");
}

func testSuiteFormat() {
    assertSuite("format.json");
}

func testSuiteDefault() {
    assertSuite("default.json");
}

func testSuiteContent() {
    assertSuite("content.json");
}

func testOptionalBignum() {
    assertSuite("optional/bignum.json");
}

func testOptionalFloatOverflow() {
    assertSuite("optional/float-overflow.json");
}

func testOptionalNonBmpRegex() {
    assertSuite("optional/non-bmp-regex.json");
}

func testOptionalEcmascriptRegex() {
    assertSuite("optional/ecmascript-regex.json");
}

func testTypeAcceptsAList() {
    def s as Schema init compile(json.decode('{"type": ["string", "null"]}'));
    testing.assertTrue(isValid($s, json.decode("null")));
    testing.assertFalse(isValid($s, json.decode("1")));
}

func testMultipleOfToleratesBinaryFloats() {
    def s as Schema init compile(json.decode('{"multipleOf": 0.01}'));
    testing.assertTrue(isValid($s, json.decode("19.99")));
    testing.assertFalse(isValid($s, json.decode("19.995")));
}

func testLengthCountsCodePoints() {
    def s as Schema init compile(json.decode('{"maxLength": 2}'));
    testing.assertTrue(isValid($s, json.decode('"éé"')));
}

func testEcmaPatternTranslatesEscapes() {
    testing.assertEqual(ecmaPattern('^\cC$'), '^\x03$');
    testing.assertEqual(ecmaPattern('\d+'), '\d+');
    testing.assertTrue(strings.startsWith(ecmaPattern('\s'), '[\t'));
    testing.assertTrue(strings.startsWith(ecmaPattern('\S'), "[^"));
    testing.assertTrue(regex.matches(ecmaPattern('^\s$'), json.asString(json.decode('" "'))));
}

func testEcmaEscapeKeepsOthers() {
    testing.assertEqual(ecmaEscape("w", "", false), '\w');
}

func testEcmaPatternTranslatesUnicodeEscapesAndDot() {
    testing.assertEqual(ecmaPattern('^\u0041\u{1F600}$'), '^\x{0041}\x{1F600}$');
    testing.assertEqual(ecmaPattern('[.]'), '[.]');
    testing.assertEqual(ecmaPattern('ab'), 'ab');
    def s as Schema init compile(json.decode('{"pattern": "^.$"}'));
    testing.assertTrue(isValid($s, json.decode('"a"')));
    testing.assertFalse(isValid($s, json.decode('"\r"')));
    testing.assertTrue(isValid(
        compile(json.decode('{"pattern": "^\\u0041$"}')),
        json.decode('"A"')));
}

func testIntegerBoundsCompareExactly() {
    def s as Schema init compile(json.decode('{"maximum": 9007199254740992}'));
    testing.assertTrue(isValid($s, json.decode("9007199254740992")));
    testing.assertFalse(isValid($s, json.decode("9007199254740993")));
}

func testHugeNumbersDoNotOverflow() {
    testing.assertTrue(isValid(compile(json.decode('{"multipleOf": 2.0}')), json.decode("1e300")));
    testing.assertFalse(isValid(compile(json.decode('{"multipleOf": 3.0}')), json.decode("1e300")));
    testing.assertFalse(isValid(compile(json.decode('{"minLength": 1e20}')), json.decode('"a"')));
}

# Integers outside int64 are exact; every keyword that reads a number takes
# them.
func testIntegersPastTheFloatRangeAreCompared() {
    def huge as string init "1" + strings.replicate("0", 400);
    for (def c in [
        ['{"maximum": 5.5}', $huge, "no"],
        ['{"minimum": 5.5}', $huge, "yes"],
        ['{"minimum": 5.5}', "-" + $huge, "no"],
        ['{"minimum": ' + $huge + '}', "1", "no"],
        ['{"exclusiveMaximum": ' + $huge + '}', "1.5", "yes"],
        ['{"maxLength": ' + $huge + '}', '"a"', "yes"],
        ['{"multipleOf": 0.5}', $huge, "yes"]
    ]) {
        def s as Schema init compile(json.decode($c[0]));
        testing.assertEqual(isValid($s, json.decode($c[1])), $c[2] == "yes");
    }
}

func testIntegersPastInt64AreRead() {
    def big as string init "18446744073709551617";
    testing.assertTrue(isValid(compile(json.decode('{"multipleOf": 1}')), json.decode($big)));
    testing.assertTrue(isValid(compile(json.decode('{"multipleOf": 0.5}')), json.decode($big)));
    testing.assertTrue(isValid(
        compile(json.decode('{"multipleOf": ' + $big + '}')),
        json.decode("0")));
    testing.assertFalse(isValid(
        compile(json.decode('{"minLength": ' + $big + '}')),
        json.decode('"a"')));
    testing.assertTrue(isValid(
        compile(json.decode('{"uniqueItems": true}')),
        json.decode("[" + $big + ", 1]")));
    testing.assertFalse(isValid(compile(json.decode('{"maximum": 1.5}')), json.decode($big)));
    testing.assertTrue(isValid(compile(json.decode('{"minimum": 1.5}')), json.decode($big)));
    testing.assertTrue(isValid(
        compile(json.decode('{"maximum": ' + $big + '}')),
        json.decode("-" + $big)));
    testing.assertEqual(intOrder("-20", "-3"), -1);
    testing.assertEqual(intOrder("20", "3"), 1);
    testing.assertEqual(intOrder("-3", "2"), -1);
    testing.assertEqual(intOrder("12", "12"), 0);
    testing.assertEqual(intOrder("-12", "-13"), 1);
}

func failTypeListOfNumbers() {
    validate(compile(json.decode('{"type": [1]}')), json.decode("1"));
}

func failPatternNotAString() {
    validate(compile(json.decode('{"pattern": 1}')), json.decode('"a"'));
}

func testMalformedValueKeywordsAreSchemaErrors() {
    testing.assertThrows("failTypeListOfNumbers", ERROR_KIND);
    testing.assertThrows("failPatternNotAString", ERROR_KIND);
}

func failBadPattern() {
    validate(compile(json.decode('{"pattern": "(?<=a)b"}')), json.decode('"ab"'));
}

func testUnsupportedPatternIsASchemaError() {
    testing.assertThrows("failBadPattern", ERROR_KIND);
}

func failNegativeMinLength() {
    validate(compile(json.decode('{"minLength": -1}')), json.decode('"a"'));
}

func testCountRejectsNegativeBounds() {
    testing.assertThrows("failNegativeMinLength", ERROR_KIND);
}

func testPatternLetsTheCallLimitThrough() {
    for (def outcome in nearTheLimit("pattern")) {
        testing.assertTrue($outcome == "true" or $outcome == "limit");
    }
}

func testMultipleOfIsExact() {
    testing.assertFalse(isValid(
        compile(json.decode('{"multipleOf": 2.0}')),
        json.decode("1000000001")));
    testing.assertFalse(isValid(
        compile(json.decode('{"multipleOf": 2}')),
        json.decode("3000000001.0")));
    testing.assertFalse(isValid(
        compile(json.decode('{"multipleOf": 0.5}')),
        json.decode("1000000000000000.25")));
    testing.assertTrue(isValid(
        compile(json.decode('{"multipleOf": 0.0001}')),
        json.decode("0.0075")));
    testing.assertTrue(isValid(
        compile(json.decode('{"multipleOf": 1e-8}')),
        json.decode("12391239123")));
    testing.assertFalse(isValid(
        compile(json.decode('{"multipleOf": 0.123456789}')),
        json.decode("1e308")));
    testing.assertTrue(isValid(
        compile(json.decode('{"multipleOf": 7}')),
        json.decode("-9223372036854775807")));
    testing.assertFalse(isValid(compile(json.decode('{"multipleOf": 2}')), json.decode("2.5")));
}

func testDecimalOfReadsTheShortestText() {
    def d as Decimal init decimalOf(json.decode("0.0075"));
    testing.assertEqual($d.coefficient, 75);
    testing.assertEqual($d.exponent, -4);
    $d = decimalOf(json.decode("-1.5e+20"));
    testing.assertEqual($d.coefficient, 15);
    testing.assertEqual($d.exponent, 19);
    testing.assertEqual(decimalOf(json.decode("1200")).exponent, 2);
    testing.assertEqual(decimalOf(json.decode("0.0")).coefficient, 0);
    testing.assertEqual(
        decimalMultiple(decimalOf(json.decode("1")), decimalOf(json.decode("1e-310"))),
        1);
    testing.assertEqual(
        decimalMultiple(decimalOf(json.decode("0.05")), decimalOf(json.decode("0.1"))),
        0);
}

func testTinyMultipleOfDoesNotOverflow() {
    def s as Schema init compile(json.decode('{"multipleOf": 1e-310}'));
    testing.assertTrue(isValid($s, json.decode("1")));
    testing.assertTrue(validate($s, json.decode("1")).valid);
}

func testPatternReadsSurrogatePairs() {
    testing.assertEqual(ecmaPattern('^\uD83D\uDE00$'), '^\x{1f600}$');
    testing.assertEqual(ecmaPattern('\uD83Dx'), '\x{D83D}x');
    def s as Schema init compile(json.decode('{"pattern": "^\\uD83D\\uDE00$"}'));
    testing.assertTrue(isValid($s, json.decode('"😀"')));
}
