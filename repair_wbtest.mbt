///|
fn rules() -> Rules {
  {
    required: ["id", "name"],
    integer: ["count"],
    trim: ["name"],
    deduplicate: true,
  }
}

///|
test "parse quoted comma, escaped quote, Unicode and CRLF" {
  let records = parse_csv(
    "\uFEFFid,name,note\r\n1,王,\"一,二\"\r\n2,李,\"A\r\nB \"\"quoted\"\"\"\r\n3,赵,ok",
  )
  assert_eq(records.length(), 4)
  assert_eq(records[1].fields[1], "王")
  assert_eq(records[1].fields[2], "一,二")
  assert_eq(records[2].fields[2], "A\r\nB \"quoted\"")
  assert_eq(records[3].line, 5)
}

///|
test "empty fields, blank line and final separator" {
  let records = parse_csv("a,b,c\n,,\n\n1,2,")
  assert_eq(records.length(), 4)
  assert_eq(records[1].fields, ["", "", ""])
  assert_eq(records[2].fields, [""])
  assert_eq(records[3].fields, ["1", "2", ""])
  assert_eq(parse_csv("").length(), 0)
}

///|
test "CSV serialization round trip canonical cells" {
  let values = [["a", "b"], ["x,y", "one\n\"two\""], ["", ""]]
  let records = parse_csv(write_csv(values))
  assert_eq(records.map(fn(row) { row.fields }), values)
  assert_eq(parse_csv(write_csv([[""]]))[0].fields, [""])
}

///|
test "invalid closing quote" {
  let rejected = try {
    ignore(parse_csv("a\n\"ok\"z"))
    false
  } catch {
    Invalid(_) => true
  }
  assert_true(rejected)
}

///|
test "unclosed quoted field" {
  let rejected = try {
    ignore(parse_csv("a\n\"missing"))
    false
  } catch {
    Invalid(_) => true
  }
  assert_true(rejected)
}

///|
test "unescaped quote in bare field" {
  let rejected = try {
    ignore(parse_csv("a\nbar\"baz"))
    false
  } catch {
    Invalid(_) => true
  }
  assert_true(rejected)
}

///|
test "NUL rejected" {
  let rejected = try {
    ignore(parse_csv("a\n\u0000"))
    false
  } catch {
    Invalid(_) => true
  }
  assert_true(rejected)
}

///|
test "blank or duplicate header rejected" {
  for input in ["", "id,id\n1,2\n", "id, \n1,2\n"] {
    let rejected = try {
      ignore(plan(input, rules()))
      false
    } catch {
      Invalid(_) => true
    }
    assert_true(rejected)
  }
}

///|
test "unknown column detected" {
  let rejected = try {
    ignore(plan("id,other,count\n1,x,2\n", rules()))
    false
  } catch {
    Invalid(_) => true
  }
  assert_true(rejected)
}

///|
test "repair plan required, integer, duplicate and narrow row" {
  let input = "id,name,count\n1, Alice ,1\n1,Alice,1\n2,,bad\n3,Bob\n"
  let p = plan(input, rules())
  assert_eq(p.input_rows, 4)
  assert_eq(p.output_rows, 3)
  assert_eq(p.issues.map(fn(issue) { issue.code }), [
    "duplicate", "required", "integer", "width",
  ])
  assert_eq(p.changes.map(fn(change) { change.code }), [
    "trim", "remove_duplicate", "canonical_csv",
  ])
  assert_eq(apply(input, p), "id,name,count\n1,Alice,1\n2,,bad\n3,Bob\n")
  assert_eq(undo(p.output_text, p), input)
}

///|
test "dedup false preserves data" {
  let input = "id,name,count\n1,Alice,01\n1,Alice,01\n"
  let p = plan(input, { ..rules(), deduplicate: false, })
  assert_eq(p.output_rows, 2)
  assert_eq(p.changes.length(), 0)
  assert_eq(p.output_text, input)
}

///|
test "lexical integer validation does not normalize IDs" {
  let input = "id,name,count\n001,A,+0002\n002,B,-30\n003,C,+\n"
  let p = plan(input, rules())
  assert_eq(p.issues.length(), 1)
  assert_eq(p.issues[0].line, 4)
  assert_eq(p.output_text, input)
}

///|
test "journal serialization supports BOM and exact newline restoration" {
  let input = "\uFEFFid,name,count\r\n1, A ,1\r\n1,A,1"
  let p = plan(input, rules())
  let same = read_journal(journal_json(p))
  assert_eq(p, same)
  assert_eq(undo(apply(input, same), same), input)
}

///|
test "stale apply or undo refused without generated output" {
  let input = "id,name,count\n1,A,1"
  let p = plan(input, rules())
  let bad_apply = try {
    ignore(apply(input + "0", p))
    false
  } catch {
    Invalid(_) => true
  }
  let bad_undo = try {
    ignore(undo(p.output_text + "\n", p))
    false
  } catch {
    Invalid(_) => true
  }
  assert_true(bad_apply)
  assert_true(bad_undo)
}

///|
test "tampered output or changed audit count refused" {
  let input = "id,name,count\n1, A ,1"
  let p = plan(input, rules())
  let bad = { ..p, output_text: "untrusted", }
  let bad_count = { ..p, input_rows: 99, }
  for entry in [bad, bad_count] {
    assert_true(
      try {
        ignore(apply(input, entry))
        false
      } catch {
        Invalid(_) => true
      },
    )
  }
}

///|
test "audit log preserves physical line locations after multiline" {
  let p = plan("id,name,count\r\n1,\"line\n name\",bad\r\n2,,2\r\n", rules())
  assert_eq(p.issues.map(fn(issue) { issue.line }), [2, 4])
}
