///|
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Rules {
  required : Array[String]
  integer : Array[String]
  trim : Array[String]
  deduplicate : Bool
}

///|
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Issue {
  line : Int32
  code : String
  column : String
  detail : String
}

///|
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Change {
  line : Int32
  code : String
  column : String
  before : Array[String]
  after : Array[String]
}

///|
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Journal {
  version : Int32
  rules : Rules
  source_text : String
  output_text : String
  input_rows : Int32
  output_rows : Int32
  issues : Array[Issue]
  changes : Array[Change]
}

///|
fn is_integer(value : String) -> Bool {
  let mut count = 0
  let mut ok = true
  for i, c in value.iter2() {
    if i == 0 && (c == '-' || c == '+') {
      continue
    }
    if c >= '0' && c <= '9' {
      count = count + 1
    } else {
      ok = false
    }
  }
  ok && count > 0
}

///|
fn contains(xs : Array[String], value : String) -> Bool {
  for x in xs {
    if x == value {
      return true
    }
  }
  false
}

///|
pub fn plan(source : String, rules : Rules) -> Journal raise RepairError {
  let rows = parse_csv(source)
  if rows.length() == 0 {
    raise Invalid("CSV has no header")
  }
  let header = rows[0].fields
  let names : Map[String, Int32] = Map([])
  for i, name in header {
    if name.trim().to_owned() == "" || names.contains(name) {
      raise Invalid("Header has empty or repeated column: \{name}")
    }
    names.set(name, i)
  }
  for cols in [rules.required, rules.integer, rules.trim] {
    for col in cols {
      if !names.contains(col) {
        raise Invalid("Rule references unknown column: \{col}")
      }
    }
  }
  let output : Array[Array[String]] = [header]
  let issues : Array[Issue] = []
  let changes : Array[Change] = []
  let seen : Map[String, Int32] = Map([])
  for i = 1; i < rows.length(); i = i + 1 {
    let row = rows[i]
    if row.fields.length() != header.length() {
      issues.push({
        line: row.line,
        code: "width",
        column: "",
        detail: "Expected \{header.length()} fields, got \{row.fields.length()}; row retained",
      })
      output.push(row.fields)
      continue
    }
    let normalized : Array[String] = []
    for j, original in row.fields {
      let col = header[j]
      let value = if contains(rules.trim, col) {
        original.trim().to_owned()
      } else {
        original
      }
      if value != original {
        changes.push({
          line: row.line,
          code: "trim",
          column: col,
          before: [original],
          after: [value],
        })
      }
      normalized.push(value)
      if contains(rules.required, col) && value.trim().to_owned() == "" {
        issues.push({
          line: row.line,
          code: "required",
          column: col,
          detail: "Required value is empty",
        })
      }
      if contains(rules.integer, col) && value != "" && !is_integer(value) {
        issues.push({
          line: row.line,
          code: "integer",
          column: col,
          detail: "Expected signed decimal digits",
        })
      }
    }
    let key = @json.to_json(normalized).stringify()
    match seen.get(key) {
      Some(first) => {
        issues.push({
          line: row.line,
          code: "duplicate",
          column: "",
          detail: "First equivalent row begins at line \{first}",
        })
        if rules.deduplicate {
          changes.push({
            line: row.line,
            code: "remove_duplicate",
            column: "",
            before: normalized,
            after: [],
          })
        } else {
          output.push(normalized)
        }
      }
      None => {
        seen.set(key, row.line)
        output.push(normalized)
      }
    }
  }
  let output_text = write_csv(output)
  if output_text != source {
    changes.push({
      line: 0,
      code: "canonical_csv",
      column: "",
      before: [],
      after: [],
    })
  }
  {
    version: 1,
    rules,
    source_text: source,
    output_text,
    input_rows: rows.length() - 1,
    output_rows: output.length() - 1,
    issues,
    changes,
  }
}

///|
pub fn read_rules(text : String) -> Rules raise {
  @json.from_json(@json.parse(text, reject_duplicate_keys=true))
}

///|
pub fn journal_json(journal : Journal) -> String {
  @json.to_json(journal).stringify(indent=2)
}

///|
pub fn read_journal(text : String) -> Journal raise {
  @json.from_json(@json.parse(text, reject_duplicate_keys=true))
}

///|
fn verify(journal : Journal) -> Unit raise RepairError {
  let regenerated = plan(journal.source_text, journal.rules)
  if journal != regenerated {
    raise Invalid("Journal invalid: not equal to recomputed deterministic plan")
  }
}

///|
/// Restrict a verified plan to the repair types approved by the reviewer.
/// Diagnostics remain active. Recompute from the original text because
/// declining trimming may change which rows count as duplicates.
pub fn select_repairs(
  journal : Journal,
  trim~ : Bool,
  deduplicate~ : Bool,
) -> Journal raise RepairError {
  verify(journal)
  let selected = {
    ..journal.rules,
    trim: if trim {
      journal.rules.trim
    } else {
      []
    },
    deduplicate: deduplicate && journal.rules.deduplicate,
  }
  plan(journal.source_text, selected)
}

///|
pub fn apply(source : String, journal : Journal) -> String raise RepairError {
  verify(journal)
  if source != journal.source_text {
    raise Invalid(
      "Input differs from journal's original text; refusing stale apply",
    )
  }
  journal.output_text
}

///|
pub fn undo(current : String, journal : Journal) -> String raise RepairError {
  verify(journal)
  if current != journal.output_text {
    raise Invalid(
      "Current text differs from journal's cleaned text; refusing unsafe undo",
    )
  }
  journal.source_text
}

///|
pub fn summary(journal : Journal) -> String {
  let out : Json = {
    "input_rows": journal.input_rows,
    "output_rows": journal.output_rows,
    "issues": @json.to_json(journal.issues),
    "changes": @json.to_json(journal.changes),
  }
  out.stringify(indent=2)
}
