struct nested { int head; union { int u; float f; }; struct { short s; }; int tail : 4; int : 0; int last; };
