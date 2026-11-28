// DumpCallersDecomp.java —— 列出目标函数的调用者并反编译（简化版，避免泛型集合）
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.symbol.Reference;
import java.io.FileWriter;
import java.io.PrintWriter;

public class DumpCallersDecomp extends GhidraScript {
    @Override
    public void run() throws Exception {
        String targets = System.getenv("GHIDRA_CALLER_TARGETS");
        String out = System.getenv("GHIDRA_CALLER_OUT");
        if (targets == null || out == null) {
            println("missing env");
            return;
        }

        DecompInterface di = new DecompInterface();
        di.openProgram(currentProgram);
        PrintWriter w = new PrintWriter(new FileWriter(out));

        String[] ts = targets.split(",");
        for (int i = 0; i < ts.length; i++) {
            String t = ts[i].trim();
            if (t.length() == 0) {
                continue;
            }
            Address addr = currentProgram.getAddressFactory().getDefaultAddressSpace().getAddress(t);
            Function f = getFunctionAt(addr);
            if (f == null) {
                w.println("// no function at " + t);
                continue;
            }
            w.println("// ===== target " + f.getName() + " @ " + addr + " =====");
            Reference[] refs = f.getEntryPoint().getReferences();
            for (int j = 0; j < refs.length; j++) {
                Function c = getFunctionContaining(refs[j].getFromAddress());
                if (c == null) {
                    continue;
                }
                w.println("// ---- caller " + c.getName() + " @ " + c.getEntryPoint() + " ----");
                DecompileResults res = di.decompileFunction(c, 60, monitor);
                if (res != null && res.decompileCompleted()) {
                    w.println(res.getDecompiledFunction().getC());
                } else {
                    w.println("// decompile failed");
                }
            }
        }
        w.close();
        println("callers decompiled -> " + out);
    }
}
