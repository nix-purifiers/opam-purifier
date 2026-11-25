import java.lang.foreign.*;
import static java.lang.foreign.ValueLayout.JAVA_INT;

class OpamNative {
    public static void main(String[] args) throws Throwable {
        System.load(args[0]);
        var lookup = SymbolLookup.loaderLookup();
        var linker = Linker.nativeLinker();
        var init = linker.downcallHandle(
            lookup.find("native_init").orElseThrow(), FunctionDescriptor.of(JAVA_INT));
        var answer = linker.downcallHandle(
            lookup.find("native_answer").orElseThrow(), FunctionDescriptor.of(JAVA_INT, JAVA_INT));
        if ((int) init.invokeExact() != 0) throw new AssertionError("init");
        for (int i = 0; i < 1000; i++) {
            if ((int) answer.invokeExact(i) != i + "Hello, Nix!".length())
                throw new AssertionError("Greeting and Fmt did not return the expected result");
        }
    }
}
