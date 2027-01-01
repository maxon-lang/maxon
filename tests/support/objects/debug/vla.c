// A struct whose size the program computes as it runs, as GNU C has it, beside one whose size it does not. build.sh records
// the commands.

struct pt { int x; long long y; };

int use_pt(struct pt *r) { return r->x; }

int sized(int n) {
	struct { int a[n]; int b; } s;
	s.b = 1;
	return s.b + (int)sizeof s;
}
