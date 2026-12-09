from std/tables import Table, toTable, `[]`

type Signed   = distinct  int8
type Unsigned = distinct uint8
proc `+=` (A :var Unsigned; B :Unsigned) {.borrow.}
proc `+`  (A, B :Unsigned) :Unsigned {.borrow.}
proc `==` (A, B :Unsigned) :bool {.borrow.}

type Op {.pure, size: sizeof(Unsigned).}= enum nop, call, store, remove, sum, stop
type ByteCode = seq[Unsigned]
proc add (B :var ByteCode; op :Op) :void= B.add(op.ord.Unsigned)
proc `$` (B :ByteCode) :system.string=
  result = ""
  for ch in B: result.add($ch.int)

type
  SyscallFn = proc (vm :var VM; argc :Unsigned) :void {.nimcall, gcsafe.}
  Syscall = object
    argc  :Unsigned
    call  :SyscallFn
  VM = object
    pos    :int= 0
    code   :ByteCode= @[]
    stack  :seq[Unsigned]= @[]
    calls  :Table[Unsigned, Syscall]


proc op    (vm :VM) :Op       {.inline.}= return vm.code[vm.pos].Op
proc value (vm :VM) :Unsigned {.inline.}= return vm.code[vm.pos]
proc move  (vm :var VM; N :SomeInteger) :void {.inline.}= vm.pos += N.int


proc sys_hello (vm :var VM; argc :Unsigned) :void {.nimcall, gcsafe.}=
  # let argc =
  # for id in 0..<argc:
  #   args.add(vm.stack.pop())
  discard (vm, argc)
  echo "hello VM"


proc run (vm :var VM) :Unsigned {.discardable.}=
  result = 0.Unsigned
  while vm.pos < vm.code.len():
    let op = vm.op()
    case op
    # STOP code
    of stop:
      result = vm.stack.pop()
      break
    # NOP
    of nop: discard
    # STORE
    of store:
      vm.move(1)
      vm.stack.add(vm.value())
    # SUM
    of sum:
      let lhs :Unsigned= vm.stack.pop()
      let rhs :Unsigned= vm.stack.pop()
      vm.stack.add(lhs + rhs)
    # CALL
    of call:
      var args :seq[Unsigned]= @[]
      vm.move(1)
      let name :Unsigned= vm.value()
      let callback :Syscall= vm.calls[name]
      callback.call(vm, callback.argc)
    # REMOVE
    of remove:
      discard vm.stack.pop()
    # next
    vm.move(1)


proc expect_value (
    vm       : var VM;
    expected : Unsigned;
  ) :bool {.discardable.}=
  var output :Unsigned= vm.run()
  result = output == expected
  if output != expected: raise newException(ValueError, "Invalid VM output value: `" & $output.int & "` Expected: " & $expected.int)


when isMainModule:
  var vm = VM(code: @[], calls: {
    0.Unsigned: Syscall(argc: 0.Unsigned, call: sys_hello)
    }.toTable)
  vm.code.add(Op.nop)
  vm.code.add(Op.store)
  vm.code.add(40.Unsigned)
  vm.code.add(Op.store)
  vm.code.add(2.Unsigned)
  vm.code.add(Op.sum)
  vm.code.add(Op.call)
  vm.code.add(0.Unsigned)
  vm.code.add(Op.stop)
  vm.run()

  # echo $(vm.expect_value(42.Unsigned))

