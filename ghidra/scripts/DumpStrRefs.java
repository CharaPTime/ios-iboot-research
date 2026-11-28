// DumpStrRefs.java —— 导出所有字符串及其引用位置（含所属函数）
import ghidra.app.script.GhidraScript;
import ghidra.program.model.listing.*;
import ghidra.program.model.symbol.*;
import java.io.*;

public class DumpStrRefs extends GhidraScript {
    @Override
    public void run() throws Exception {
        String out = System.getenv("GHIDRA_STR_OUT");
        if (out == null) out = "/tmp/ghidra_strrefs.txt";
        PrintWriter w = new PrintWriter(new FileWriter(out));
        w.println("# stringAddr\tstring\trefAddr\tfunction");
        DataIterator it = currentProgram.getListing().getDefinedData(true);
        int n = 0;
        while (it.hasNext() && !monitor.isCancelled()) {
            Data d = it.next();
            if (!d.hasStringValue()) continue;
            Object v = d.getValue();
            if (v == null) continue;
            String s = v.toString();
            if (s.length() < 3 || s.length() > 80) continue;
            for (Reference r : getReferencesTo(d.getAddress())) {
                Function f = getFunctionContaining(r.getFromAddress());
                w.println(d.getAddress() + "\t" + s.replace("\n", "\\n")
                        + "\t" + r.getFromAddress() + "\t"
                        + (f == null ? "-" : f.getName()));
                n++;
            }
        }
        w.close();
        println("strrefs: " + n + " -> " + out);
    }
}
