#:_________________________________________________________
#  nonim  |  Copyright (C) Ivan Mar (sOkam!)  |  MPL-2.0  :
#:_________________________________________________________
import ./data


proc named_fields *() :TestData=
  const input_name1  = "a"
  const input_value1 = "b"
  const input_name2  = "c"
  const input_value2 = "1"
  const input_source = input_name1 & input_value1 & input_name2 & input_value2 & "567890Z"
  result = create(input_source)
  let name1_loc  = astTF.Location(start: 0, `end`: input_name1.len - 1)
  let value1_loc = astTF.Location(start: name1_loc.`end` + 1, `end`: name1_loc.`end` + input_value1.len)
  let name2_loc  = astTF.Location(start: value1_loc.`end` + 1, `end`: value1_loc.`end` + input_name2.len)
  let value2_loc = astTF.Location(start: name2_loc.`end` + 1, `end`: name2_loc.`end` + input_value2.len)
  let value1_id  = result.ast.add_expression(astTF.Expression(kind: astTF.eIdentifier, identifier: astTF.ExpressionIdentifier(name: astTF.Identifier(location: value1_loc))))
  let value2_id  = result.ast.add_expression(astTF.Expression(kind: astTF.eLiteral, literal: astTF.ExpressionLiteral(kind: astTF.LiteralKind.integer, value: value2_loc)))
  let field2_id  = result.ast.add_binding(astTF.Binding(name: some(astTF.Identifier(location: name2_loc)), value: some(value2_id), field: some(true)))
  let field1_id  = result.ast.add_binding(astTF.Binding(name: some(astTF.Identifier(location: name1_loc)), value: some(value1_id), field: some(true), next: some(field2_id)))
  result.id      = result.ast.add_expression(astTF.Expression(kind: astTF.eObject, `object`: astTF.ExpressionObject(fields: field1_id)))
