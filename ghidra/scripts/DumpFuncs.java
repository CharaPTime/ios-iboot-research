// DumpFuncs.java —— Ghidra 无头脚本：导出函数列表（地址/名称/大小/调用者数）
import ghidra.app.script.GhidraScript;
import ghidra.program.model.listing.*;
import java.io.*;

public class DumpFuncs extends GhidraScript {
    @Override
    public void run() throws Exception {
        String out = System.getenv("GHIDRA_DUMP_OUT");
        if (out == null) out = "/tmp/ghidra_funcs.txt";
        PrintWriter w = new PrintWriter(new FileWriter(out));
        FunctionManager fm = currentProgram.getFunctionManager();
        w.println("# addr, name, size, callers");
        for (Function f : fm.getFunctions(true)) {
            int callers = f.getCallingFunctions(monitor).size();
            w.println(String.format("%s %s %d %d",
                    f.getEntryPoint().toString(), f.getName(),
                    f.getBody().getNumAddresses(), callers));
        }
        w.close();
        println("dumped to " + out);
    }
}
