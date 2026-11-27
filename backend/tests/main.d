/// Test runner entry point: D runs all `unittest` blocks (modules + tests/) before main.
module main;

import authflow;
import catalogflow;
import transferflow;

void main()
{
    import std.stdio : writeln;
    writeln("all unit and integration tests passed");
}
