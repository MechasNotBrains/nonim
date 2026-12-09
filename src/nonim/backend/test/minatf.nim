#:_________________________________________________________
#  nonim  |  Copyright (C) Ivan Mar (sOkam!)  |  MPL-2.0  :
#:_________________________________________________________
# @deps std
from std/os import `/`, parentDir, createDir
from std/options import some, get, isNone
from std/strutils import toLowerAscii
# @deps tests
import minitest
# @deps nonim
import ../../backend/minatf
import ../../ast as astTF
import ../../codegen/C
import ../../cli
from ../../cli/output import source_ext


const cases_dir = currentSourcePath().parentDir()/"cases"
const tmp_dir   = "./bin/.tests/minatf"

proc case_expected_c (name :string) :string=
  readFile(cases_dir/name/"expected.c")

proc case_expected_h (name :string) :string=
  readFile(cases_dir/name/"expected.h")


describe "nonim.minatf | astTF to Target":
  it "must generate a procedure declaration from an .atf file", proc() =
    let options = options_parse(@["--backend:minatf", "cc", cases_dir/"atf_procedure_declaration"/"input.atf"])
    minatf.generate(options).modules[0].definitions.eq case_expected_c("atf_procedure_declaration")
    minatf.generate(options).modules[0].declarations.eq case_expected_h("atf_procedure_declaration")

  it "must write each module into the code directory under its module path", proc() =
    let options = options_parse(@["--backend:minatf", "--cacheDir:" & tmp_dir/"cache", "--codeDir:" & tmp_dir/"code", "cc", cases_dir/"atf_module_path"/"input.atf"])
    minatf.run(options)
    readFile(tmp_dir/"code"/"api"/"utility.h").eq case_expected_h("atf_module_path")

  it "must generate consecutive declarations without merging them into a block", proc() =
    let source = options_parse(@["--backend:minatf", "cc", cases_dir/"atf_type_separate"/"input.cm"])
    let input  = tmp_dir/"atf_type_separate"/"input.atf"
    createDir(input.parentDir())
    writeFile(input, minatf.atf(source).toJson())
    let options = options_parse(@["--backend:minatf", "cc", input])
    minatf.generate(options).modules[0].definitions.eq readFile(cases_dir/"atf_type_separate"/"expected.cm")

proc atf_generate (language :string) =
  let input = tmp_dir/language/"input.atf"
  var ast   = readFile(cases_dir/"atf_target"/"input.atf").fromJson()
  ast.metadata = some(Metadata(language: some(language)))
  createDir(input.parentDir())
  writeFile(input, ast.toJson())
  let options = options_parse(@["--backend:minatf", "--cacheDir:" & tmp_dir/language/"cache", "--codeDir:" & tmp_dir/language/"code", "cc", input])
  minatf.run(options)
  let extension = minatf.extension(language)
  readFile(tmp_dir/language/"code"/"api"/("utility" & extension)).eq readFile(cases_dir/"atf_target"/("expected" & extension))
  if language != ($Language.C).toLowerAscii(): return
  readFile(tmp_dir/language/"code"/"api"/"utility.h").eq case_expected_h("atf_target")

describe "nonim.minatf | astTF to every Language":
  for language in Language:
    it "must generate the " & $language & " language declared by the .atf", proc() =
      atf_generate(($language).toLowerAscii())

describe "nonim.minatf | astTF to every Backend source":
  for backend in Backend:
    if backend.source_ext().len == 0: continue
    it "must generate the " & $backend & " source declared by the .atf", proc() =
      atf_generate($backend)

proc affix_operator (ast :astTF.Ast; id :astTF.Id) :string=
  let location = ast.data.expressions.get[id].affix.operator
  ast.data.modules[0].source[location.start .. location.`end`]

proc arrow_value (ast :astTF.Ast; index :int) :astTF.Id=
  ast.data.bindings.get[index].value.get

proc arrow_ast () :astTF.Ast=
  minatf.atf(options_parse(@["--backend:minatf", "c", cases_dir/"atf_arrow"/"input.cm"]))

describe "nonim.minatf | Arrow Operator":
  it "must parse an arrow inside of each side of a binary operator", proc() =
    let ast   = arrow_ast()
    let value = ast.data.expressions.get[ast.arrow_value(0)].affix
    ast.affix_operator(ast.arrow_value(0)).eq "+"
    ast.affix_operator(value.left.get).eq "->"
    ast.affix_operator(value.right.get).eq "->"

  it "must keep the precedence of the operators around an arrow", proc() =
    let ast     = arrow_ast()
    let value   = ast.data.expressions.get[ast.arrow_value(1)].affix
    ast.affix_operator(ast.arrow_value(1)).eq "and"
    ast.affix_operator(value.left.get).eq "<="
    ast.affix_operator(value.right.get).eq "->"
    let compare = ast.data.expressions.get[value.left.get].affix
    ast.affix_operator(compare.left.get).eq "->"
    ast.affix_operator(compare.right.get).eq "->"

  it "must parse a chain of arrows from the left", proc() =
    let ast   = arrow_ast()
    let value = ast.data.expressions.get[ast.arrow_value(2)].affix
    ast.affix_operator(ast.arrow_value(2)).eq "->"
    ast.affix_operator(value.left.get).eq "->"
    ast.data.expressions.get[value.right.get].kind.eq astTF.eIdentifier

  it "must parse an arrow inside of the suffixes after it", proc() =
    let ast     = arrow_ast()
    let call    = ast.data.expressions.get[ast.arrow_value(4)]
    call.kind.eq astTF.eCall
    let last    = ast.data.expressions.get[call.call.name].affix
    ast.affix_operator(call.call.name).eq "."
    let indexed = ast.data.expressions.get[last.left.get]
    indexed.kind.eq astTF.eIndexed
    let first   = ast.data.expressions.get[indexed.indexed.`object`].affix
    ast.affix_operator(indexed.indexed.`object`).eq "."
    ast.affix_operator(first.left.get).eq "->"

  it "must parse an arrow inside of a prefix", proc() =
    let ast   = arrow_ast()
    let value = ast.data.expressions.get[ast.arrow_value(5)].affix
    value.left.isNone.eq true
    ast.affix_operator(value.right.get).eq "->"

  it "must parse an arrow to a backquoted name inside of a binary operator", proc() =
    let ast   = arrow_ast()
    let value = ast.data.expressions.get[ast.arrow_value(6)].affix
    ast.affix_operator(ast.arrow_value(6)).eq "*"
    ast.affix_operator(value.left.get).eq "->"

describe "nonim.minatf | Double Ampersand and Double Pipe":
  it "must parse double ampersand and double pipe with the power of and and or", proc() =
    let ast   = arrow_ast()
    let value = ast.data.expressions.get[ast.arrow_value(7)].affix
    ast.affix_operator(ast.arrow_value(7)).eq "||"
    ast.affix_operator(value.left.get).eq "=="
    ast.affix_operator(value.right.get).eq "&&"
    let right = ast.data.expressions.get[value.right.get].affix
    ast.affix_operator(right.left.get).eq "=="
    ast.affix_operator(right.right.get).eq "<="

describe "nonim.minatf | Hexadecimal Literals":
  it "must keep the hexadecimal text of an integer literal", proc() =
    let ast      = arrow_ast()
    let location = ast.data.expressions.get[ast.arrow_value(8)].literal.value
    ast.data.modules[0].source[location.start .. location.`end`].eq "0x7FFFFFFF"

describe "nonim.minatf | Source to astTF":
  it "must convert a source file to astTF", proc() =
    let options = options_parse(@["--backend:minatf", "c", cases_dir/"atf_from_lang"/"input.nim"])
    minatf.atf(options).C().modules[0].definitions.eq case_expected_c("atf_from_lang")
    minatf.atf(options).C().modules[0].declarations.eq case_expected_h("atf_from_lang")

  it "must declare nim as the language of a nim source file", proc() =
    let options = options_parse(@["--backend:minatf", "c", cases_dir/"atf_from_lang"/"input.nim"])
    minatf.atf(options).metadata.get.language.get.eq "nim"

  it "must declare minc as the language of a minc source file", proc() =
    let options = options_parse(@["--backend:minatf", "c", cases_dir/"atf_from_lang"/"input.cm"])
    minatf.atf(options).metadata.get.language.get.eq "minc"

  it "must declare minz as the language of a minz source file", proc() =
    let options = options_parse(@["--backend:minatf", "c", cases_dir/"atf_from_lang"/"input.zm"])
    minatf.atf(options).metadata.get.language.get.eq "minz"

  it "must store locations with their last character inclusive", proc() =
    let options = options_parse(@["--backend:minatf", "c", cases_dir/"literal_char"/"input.nim"])
    let ast     = minatf.atf(options)
    let name    = ast.data.bindings.get[0].name.get.location
    (name.`end` - name.start).eq uint64(5)
    ast.data.modules[0].source[name.start .. name.`end`].eq "letter"

  it "must add every local module reached through imports to the astTF modules", proc() =
    let options = options_parse(@["--backend:minatf", "c", cases_dir/"atf_import_modules"/"input.untyped_c.nim"])
    var paths :seq[string]
    for module in minatf.atf(options).data.modules: paths.add module.path
    paths.eq @["input.untyped_c.nim", "first.nim", "second.nim", "nested/third.nim"]

  it "must write the astTF of a source file into a single .atf file", proc() =
    let options = options_parse(@["--backend:minatf", "--binDir:" & tmp_dir, "c", cases_dir/"atf_from_lang"/"input.nim"])
    minatf.run(options)
    let written = readFile(tmp_dir/"input.atf").fromJson()
    written.C().modules[0].definitions.eq case_expected_c("atf_from_lang")
    written.C().modules[0].declarations.eq case_expected_h("atf_from_lang")
