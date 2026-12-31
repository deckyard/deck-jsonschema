# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# jsonschema - white-box tests for the evaluate topic.
# Spliced into jsonschema_test.j via include - run with:
#   jennifer test src/jsonschema_test.j

# An instance nested past the interpreter's call-depth limit under a
# recursive schema: the "limit" error passes on unchanged from both entry
# points, so a caller tells it apart from a malformed schema.
func testTooDeepAnInstanceIsKindLimit() {
    def s as Schema init compile(json.decode('{"items": {"$ref": "#"}}'));
    def deep as json.Value init json.decode(strings.replicate("[", 900) +
        strings.replicate("]", 900));
    for (def fast in [false, true]) {
        try {
            if ($fast) {
                isValid($s, $deep);
            } else {
                validate($s, $deep);
            }
            testing.assertTrue(false);
        } catch (e) {
            testing.assertEqual($e.kind, "limit");
        }
    }
}

func testSuiteAllOf() {
    assertSuite("allOf.json");
}

func testSuiteAnyOf() {
    assertSuite("anyOf.json");
}

func testSuiteOneOf() {
    assertSuite("oneOf.json");
}

func testSuiteNot() {
    assertSuite("not.json");
}

func testSuiteIfThenElse() {
    assertSuite("if-then-else.json");
}

func testSuiteRef() {
    assertSuite("ref.json");
}

func testSuiteDynamicRef() {
    assertSuite("dynamicRef.json");
}

func testSuiteInfiniteLoopDetection() {
    assertSuite("infinite-loop-detection.json");
}

func testSuiteDefs() {
    assertSuite("defs.json");
}

func testOptionalDynamicRef() {
    assertSuite("optional/dynamicRef.json");
}

func testValidateReportsEveryError() {
    def s as Schema init compile(json.decode('{"properties": {"a": {"type": "string"},' +
        ' "b": {"minimum": 3}}, "required": ["c"]}'));
    def r as Result init validate($s, json.decode('{"a": 1, "b": 2}'));
    testing.assertFalse($r.valid);
    testing.assertEqual(len($r.errors), 3);
    testing.assertEqual($r.errors[0].instancePath, "/a");
    testing.assertEqual($r.errors[0].schemaPath, "/properties/a/type");
    testing.assertEqual($r.errors[0].keyword, "type");
    testing.assertEqual($r.errors[1].message, "must be >= 3");
}

func testIsValidStopsEarly() {
    def s as Schema init compile(json.decode('{"type": "integer", "minimum": 10}'));
    testing.assertTrue(isValid($s, json.decode("12")));
    testing.assertFalse(isValid($s, json.decode("1.5")));
}

func testSchemaPathFollowsRefs() {
    def s as Schema init compile(json.decode('{"$defs": {"pos": {"minimum": 1}},' +
        ' "items": {"$ref": "#/$defs/pos"}}'));
    def r as Result init validate($s, json.decode("[1, 0]"));
    testing.assertEqual($r.errors[0].instancePath, "/1");
    testing.assertEqual($r.errors[0].schemaPath, "/items/$ref/minimum");
}

func testDescribe() {
    def s as Schema init compile(json.decode('{"type": "string"}'));
    testing.assertEqual(describe(validate($s, json.decode('"ok"'))), "");
    testing.assertEqual(
        describe(validate($s, json.decode("1"))),
        "(root): expected string, got integer [/type]\n");
}

func testMergeUnitesAnnotations() {
    def a as Outcome init pass();
    $a.props["x"] = true;
    $a.items = 2;
    def b as Outcome init pass();
    $b.props["y"] = true;
    $b.items = 1;
    $b.valid = false;
    def m as Outcome init merge($a, $b);
    testing.assertFalse($m.valid);
    testing.assertEqual(len($m.props), 2);
    testing.assertEqual($m.items, 2);
}

func failUnresolvableRef() {
    validate(compile(json.decode('{"$ref": "#/$defs/missing"}')), json.decode("1"));
}

func testUnresolvableRefIsASchemaError() {
    testing.assertThrows("failUnresolvableRef", ERROR_KIND);
}

func failRefCycle() {
    validate(
        compile(json.decode('{"$defs": {"a": {"$ref": "#/$defs/b"}, "b": {"$ref": "#/$defs/a"}},' +
            ' "$ref": "#/$defs/a"}')),
        json.decode("1"));
}

func testRefCycleIsASchemaError() {
    testing.assertThrows("failRefCycle", ERROR_KIND);
}

func nested(depth as int) {
    def text as string init "0";
    for (def i in 0..$depth) {
        $text = "[" + $text + "]";
    }
    return json.decode($text);
}

func testDeepRecursiveInstanceIsNotACycle() {
    def s as Schema init compile(json.decode('{"items": {"$ref": "#"}}'));
    testing.assertTrue(isValid($s, nested(300)));
}

func failTooDeep() {
    isValid(compile(json.decode('{"items": {"$ref": "#"}}')), nested(999));
}

func testTooDeepIsKindLimit() {
    testing.assertThrows("failTooDeep", "limit");
}

func testDescribeKeepsOneLinePerFailure() {
    def s as Schema init compile(json.decode('{"additionalProperties": {"type": "string"}}'));
    def text as string init describe(validate($s, json.decode('{"a\nb": 1}')));
    testing.assertEqual(len(strings.split($text, "\n")), 2);
}

func testIntoAppliesIds() {
    def s as Schema init compile(json.decode("true"));
    def next as Here init into(
        $s,
        start($s, false),
        json.decode('{"$id": "https://x.test/s.json"}'),
        "/items",
        "/0");
    testing.assertEqual($next.base, "https://x.test/s.json");
    testing.assertEqual($next.schemaPath, "/items");
    testing.assertEqual($next.instancePath, "/0");
    testing.assertEqual($next.scope, DEFAULT_BASE + "\nhttps://x.test/s.json\n");
}

func testOneOfNamesTheMatches() {
    def s as Schema init compile(json.decode('{"oneOf": [{"type": "integer"}, {"minimum": 0}]}'));
    testing.assertEqual(
        validate($s, json.decode("1")).errors[0].message,
        "matches oneOf schemas 0 and 1, not one");
}

func testARefCycleThroughApplicatorsIsASchemaError() {
    for (def text in [
        '{"anyOf":[{"allOf":[{"oneOf":[{"not":{"not":{"$ref":"#"}}}]}]}]}',
        '{"if": {"$ref": "#/$defs/a"}, "$defs": {"a": {"allOf": [{"$dynamicRef": "#"}]}}}',
        '{"$ref": "#/$defs/a", "$defs": {"a": {"$ref": "b"}, "b": {"$id": "b", "$ref": "root.json"}}}'
    ]) {
        def s as Schema init compile(json.decode($text));
        testing.assertThrowsArgs("validate", [$s, json.decode("1")], ERROR_KIND);
        testing.assertThrowsArgs("isValid", [$s, json.decode("1")], ERROR_KIND);
    }
}

func testALongChainOfRefsIsNotACycle() {
    def defs as list of string init [];
    for (def i in 0..250) {
        $defs[] = '"d' + convert.toString($i) + '": {"$ref": "#/$defs/d' +
            convert.toString($i + 1) + '"}';
    }
    def s as Schema init compile(json.decode('{"$ref": "#/$defs/d0", "$defs": {' +
        strings.join($defs, ", ") + ', "d250": {"type": "null"}}}'));
    testing.assertTrue(isValid($s, json.decode("null")));
    testing.assertFalse(isValid($s, json.decode("1")));
}

func testOneTargetTwiceAtALocationIsNotACycle() {
    def s as Schema init compile(json.decode('{"allOf": [{"$ref": "#/$defs/a"}, ' +
        '{"allOf": [{"$ref": "#/$defs/a"}]}], "$defs": {"a": {"type": "null"}}}'));
    testing.assertTrue(isValid($s, json.decode("null")));
}
