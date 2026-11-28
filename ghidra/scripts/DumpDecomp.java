// DumpDecomp.java —— 反编译指定函数（地址由环境变量 GHIDRA_DECOMP_ADDRS 传入，逗号分隔）
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.*;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import java.io.*;

public class DumpDecomp extends GhidraScript {
    @Override
    public void run() throws Exception {
        String addrs = System.getenv("GHIDRA_DECOMP_ADDRS");
        String out = System.getenv("GHIDRA_DECOMP_OUT");
        if (addrs == null || out == null) {
            println("need GHIDRA_DECOMP_ADDRS and GHIDRA_DECOMP_OUT");
            return;
        }
        DecompInterface di = new DecompInterface();
        di.openProgram(currentProgram);
        PrintWriter w = new PrintWriter(new FileWriter(out));
        for (String a : addrs.split(",")) {
            a = a.trim();
            if (a.isEmpty()) continue;
            Address addr = currentProgram.getAddressFactory().getDefaultAddressSpace().getAddress(a);
            Function f = getFunctionAt(addr);
            if (f == null) { w.println("// no function at " + a); continue; }
            DecompileResults res = di.decompileFunction(f, 60, monitor);
            w.println("// ===== " + f.getName() + " @ " + addr + " =====");
            if (res != null && res.decompileCompleted()) {
                w.println(res.getDecompiledFunction().getC());
            } else {
                w.println("// decompile failed");
            }
            w.println();
        }
        w.close();
        println("decompiled -> " + out);
    }
}
