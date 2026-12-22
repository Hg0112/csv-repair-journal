///|
let max_input : Int64 = 4194304

///|
let max_journal : Int64 = 67108864

///|
async fn read_utf8(path : String, limit : Int64) -> String {
  guard @fs.kind(path) == Regular else { fail("Not a regular file: \{path}") }
  let f = @fs.open(path, mode=ReadOnly)
  defer f.close()
  let size = f.size()
  guard size <= limit else { fail("Input exceeds configured size limit") }
  let bytes = f.read_all()
  guard bytes.length().to_int64() <= limit else {
    fail("Input grew beyond configured size limit")
  }
  @utf8.decode(bytes[:], ignore_bom=false)
}

///|
async fn save_new(path : String, data : String) -> Unit {
  @fs.write_binary(
    path,
    @utf8.encode(data[:])[:],
    create_mode=CreateNew,
    permission=0o600,
  )
}

///|
/// A journal produced by the CLI must be executable by the same CLI.
/// Canonicalization can increase file size even without adding any data.
async fn save_plan(path : String, plan : @repair.Journal) -> Unit {
  guard @utf8.encode(plan.output_text[:]).length().to_int64() <= max_input else {
    fail(
      "Repaired output exceeds 4 MiB limit; cannot create an applicable journal",
    )
  }
  let encoded = @repair.journal_json(plan)
  guard @utf8.encode(encoded[:]).length().to_int64() <= max_journal else {
    fail("Journal exceeds configured size limit")
  }
  save_new(path, encoded)
}

///|
fn usage() -> String {
  "csv-repair-journal\n  check INPUT.csv RULES.json\n  plan INPUT.csv RULES.json NEW.journal.json\n  select JOURNAL.json trim-only|deduplicate-only|all|neither NEW.journal.json\n  apply INPUT.csv JOURNAL.json NEW.csv\n  undo CLEANED.csv JOURNAL.json RESTORED.csv\nUTF-8 only; output paths must not exist. Keep journals private: they contain original and repaired data."
}

///|
async fn run(args : ArrayView[String]) -> Int32 {
  match args {
    ["check", input, rules_path] => {
      let p = @repair.plan(
        read_utf8(input, max_input),
        @repair.read_rules(read_utf8(rules_path, 1048576)),
      )
      println(@repair.summary(p))
      if p.issues.length() == 0 {
        0
      } else {
        2
      }
    }
    ["plan", input, rules_path, journal] => {
      let p = @repair.plan(
        read_utf8(input, max_input),
        @repair.read_rules(read_utf8(rules_path, 1048576)),
      )
      save_plan(journal, p)
      println(@repair.summary(p))
      0
    }
    ["select", journal, mode, output] => {
      let source = @repair.read_journal(read_utf8(journal, max_journal))
      let (trim, deduplicate) = match mode {
        "trim-only" => (true, false)
        "deduplicate-only" => (false, true)
        "all" => (true, true)
        "neither" => (false, false)
        _ =>
          fail(
            "Select mode must be trim-only, deduplicate-only, all or neither",
          )
      }
      let p = @repair.select_repairs(source, trim~, deduplicate~)
      save_plan(output, p)
      println(@repair.summary(p))
      0
    }
    ["apply", input, journal, output] => {
      let plan = @repair.read_journal(read_utf8(journal, max_journal))
      let result = @repair.apply(read_utf8(input, max_input), plan)
      guard @utf8.encode(result[:]).length().to_int64() <= max_input else {
        fail("Repaired output exceeds 4 MiB limit")
      }
      save_new(output, result)
      println("Applied verified journal to new file")
      0
    }
    ["undo", input, journal, output] => {
      let plan = @repair.read_journal(read_utf8(journal, max_journal))
      let result = @repair.undo(read_utf8(input, max_input), plan)
      save_new(output, result)
      println("Restored original UTF-8 bytes to new file")
      0
    }
    ["--help"] | ["-h"] => {
      println(usage())
      0
    }
    _ => {
      @stdio.stderr.text.write(usage() + "\n")
      1
    }
  }
}

///|
async fn main {
  let code = run(@env.args()[1:]) catch {
    @repair.RepairError::Invalid(message) => {
      @stdio.stderr.text.write(message + "\n")
      1
    }
    error => {
      @stdio.stderr.text.write("Error: \{error}\n")
      1
    }
  }
  @env.exit(code)
}
