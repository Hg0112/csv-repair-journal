///|
pub suberror RepairError {
  Invalid(String)
}

///|
#derive(Eq, Debug)
pub(all) struct CsvRow {
  line : Int32
  fields : Array[String]
}

///|
priv enum State {
  Start
  Bare
  Quoted
  Closed
}

///|
pub fn parse_csv(text : String) -> Array[CsvRow] raise RepairError {
  let chars = text.to_array()
  let rows : Array[CsvRow] = []
  let mut fields : Array[String] = []
  let mut field = StringBuilder()
  let mut state = Start
  let mut active = false
  let mut line = 1
  let mut start_line = 1
  let mut i = 0
  if chars.length() > 0 && chars[0] == '\uFEFF' {
    i = 1
  }
  while i < chars.length() {
    let c = chars[i]
    if c == '\u0000' {
      raise Invalid("NUL at physical line \{line}")
    }
    active = true
    match state {
      Quoted =>
        if c == '"' {
          state = Closed
        } else {
          field.write_char(c)
          if c == '\n' {
            line = line + 1
          }
          if c == '\r' && (i + 1 == chars.length() || chars[i + 1] != '\n') {
            line = line + 1
          }
        }
      Closed =>
        if c == '"' {
          field.write_char('"')
          state = Quoted
        } else if c == ',' {
          fields.push(field.to_string())
          field = StringBuilder()
          state = Start
        } else if c == '\r' || c == '\n' {
          fields.push(field.to_string())
          rows.push({ line: start_line, fields, })
          fields = []
          field = StringBuilder()
          state = Start
          if c == '\r' && i + 1 < chars.length() && chars[i + 1] == '\n' {
            i = i + 1
          }
          line = line + 1
          start_line = line
          active = false
        } else {
          raise Invalid(
            "Unexpected character after closing quote at physical line \{line}",
          )
        }
      Start | Bare =>
        if c == '"' {
          match state {
            Start => state = Quoted
            _ => raise Invalid("Unexpected quote at physical line \{line}")
          }
        } else if c == ',' {
          fields.push(field.to_string())
          field = StringBuilder()
          state = Start
        } else if c == '\r' || c == '\n' {
          fields.push(field.to_string())
          rows.push({ line: start_line, fields, })
          fields = []
          field = StringBuilder()
          state = Start
          if c == '\r' && i + 1 < chars.length() && chars[i + 1] == '\n' {
            i = i + 1
          }
          line = line + 1
          start_line = line
          active = false
        } else {
          field.write_char(c)
          state = Bare
        }
    }
    i = i + 1
  }
  match state {
    Quoted =>
      raise Invalid("Unclosed quoted field at physical line \{start_line}")
    _ => ()
  }
  if active {
    fields.push(field.to_string())
    rows.push({ line: start_line, fields, })
  }
  rows
}

///|
pub fn write_csv(rows : Array[Array[String]]) -> String {
  let out = StringBuilder()
  for row in rows {
    for index, value in row {
      if index > 0 {
        out.write_char(',')
      }
      let mut quoted = false
      for c in value.iter() {
        if c == ',' || c == '"' || c == '\n' || c == '\r' {
          quoted = true
        }
      }
      // A single empty field must not be confused with an empty file.
      if row.length() == 1 && value == "" {
        quoted = true
      }
      if quoted {
        out.write_char('"')
        for c in value.iter() {
          if c == '"' {
            out.write_char('"')
          }
          out.write_char(c)
        }
        out.write_char('"')
      } else {
        out.write_string(value)
      }
    }
    out.write_char('\n')
  }
  out.to_string()
}
