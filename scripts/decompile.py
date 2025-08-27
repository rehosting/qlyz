# decompile.py
# @category: Headless

from ghidra.app.decompiler import DecompInterface, DecompileOptions
from ghidra.app.decompiler.parallel import ParallelDecompiler
from ghidra.program.model.address import AddressSet
from ghidra.util.task import ConsoleTaskMonitor
from generic.concurrent import QCallback
import sys

try:
    args = getScriptArgs()
except NameError:
    args = sys.argv[1:]

if not args or not args[0]:
    sys.stderr.write("ERROR: Missing output file argument. Usage: decompile.py <output_file>\n")
    sys.exit(1)

output_path = args[0]
program = getCurrentProgram()
function_manager = program.getFunctionManager()
funcs = list(function_manager.getFunctions(True))
addr_set = AddressSet()
for f in funcs:
    addr_set.add(f.getEntryPoint())

def _should_skip(function, c_code):
    # Skip thunks
    try:
        if function.isThunk():
            return True
    except Exception:
        pass
    # Skip empty or erroring functions
    if not c_code or not c_code.strip():
        return True
    s = c_code
    if ("FAILED to decompile" in s or
        "Bad instruction" in s or
        "Truncating control flow" in s or
        "halt_baddata" in s or
        "Unable to disassemble EXTERNAL block location" in s or
        "halt_baddata();" in s):
        return True
    return False

class DecompileCallback(QCallback):
    def __init__(self, program):
        QCallback.__init__(self)
        self.program = program
    def process(self, function, monitor):
        di = DecompInterface()
        di.openProgram(self.program)
        # Align options with GUI defaults and helpful simplifications
        try:
            opts = DecompileOptions()
            # Initialize from program so analysis-derived settings carry over
            opts.grabFromProgram(self.program)
            di.setOptions(opts)
            di.setSimplificationStyle("decompile")
        except Exception:
            # Older Ghidra versions tolerate missing options; continue
            pass
        try:
            results = di.decompileFunction(function, 120, monitor)
            if results.decompileCompleted() and results.getDecompiledFunction() is not None:
                c_code = results.getDecompiledFunction().getC()
                if _should_skip(function, c_code):
                    return None
                entry_offset = function.getEntryPoint().getOffset()
                return (entry_offset, c_code + "\n" )
            else:
                sys.stderr.write("// FAILED to decompile function: " + function.getName() + "\n")
                sys.stderr.write("// " + str(results.getErrorMessage()) + "\n")
                return None
        except Exception as e:
            sys.stderr.write("// EXCEPTION decompiling function: " + function.getName() + " -> " + str(e) + "\n")
            return None
        finally:
            di.dispose()

callback = DecompileCallback(program)
results = ParallelDecompiler.decompileFunctions(callback, program, addr_set, ConsoleTaskMonitor())
with open(output_path, 'w') as out:
    for r in sorted([x for x in results if x], key=lambda x: x[0]):
        out.write(r[1])