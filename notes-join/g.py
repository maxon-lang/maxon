import os,subprocess,re,sys
S=os.path.dirname(os.path.abspath(__file__))
import os as _o
C={"new":_o.environ.get("NEW","TREES/1131/temp/843/diag"),"old":"TREES/1132","mid":"TREES/1131/temp/843/base"}
PRE='''typealias Index = int(0 to 10)

typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

typealias Word = int(0 to 500)

typealias Big = int(0 to u64.max)

typealias Neg = int(-50 to 50)

typealias Price = float(0.0 to 10.0)

enum Colour
	red = 5
	green = 700
end 'Colour'

enum Cold
	minus = -5
	plus = 60
end 'Cold'

enum Plain
	one
	two
	three
end 'Plain'

type Marker
	var n as Index

	static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'Marker'

type Cell uses T
	export var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'
end 'Cell'

type Rec
	export var amount as Amount

	static function make() returns Self
		return Self{amount: 33}
	end 'make'

	export function get() returns Amount
		return self.amount
	end 'get'
end 'Rec'

union Duo uses A, B
	both(first A, second B)
	left(first A)
	nothing
end 'Duo'

function marked(x Marker)
end 'marked'

function wideF(a Other) returns Amount
	return a mod 101
end 'wideF'

function idx() returns Index
	return 7
end 'idx'

function amt() returns Amount
	return 40
end 'amt'

function word() returns Word
	return 400
end 'word'

function big() returns Big
	return 18446744073709551610
end 'big'

function neg() returns Neg
	return -20
end 'neg'

function price() returns Price
	return 2.5
end 'price'

function rec() returns Rec
	return Rec.make()
end 'rec'

function yes() returns bool
	return idx() == 7
end 'yes'

function pick(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'pick'

function pick3(consumes a T, consumes b T, consumes c T) uses T returns Array with T where T implements Droppable
	return [a, b, c]
end 'pick3'

'''
def run(name,src,cmd="execute",which="new"):
  d=S+"/p/"+name; os.makedirs(d,exist_ok=True); open(d+"/main.maxon","w").write(src)
  try: r=subprocess.run([C[which]+"/maxon-bin/.maxon/maxon"]+cmd.split()+[d],capture_output=True,text=True,cwd=S,env={**os.environ,"HOME":S+"/home-"+which},timeout=200)
  except subprocess.TimeoutExpired: return 999,"TIMEOUT"
  return r.returncode,(r.stdout+r.stderr).replace(d+"/","").replace("p/"+name+"/","")
if __name__=="__main__":
  # cases file: "name | expr" per line, or blocks "== name" + body
  print("")
