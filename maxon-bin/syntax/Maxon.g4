// The syntax of the language maxon compiles, and the AST it parses into. tools/gen/grammar turns this file
// into the parser (parser_gen.maxon), the token kinds and the lexer's DFA (tokens_gen.maxon), the AST nodes and
// keywords (maxon-bin/ast/nodes_gen.maxon), the keywords the converter (tools/convert/) reserves, and with keywords.tsv, the class
// of each keyword in an editor, the editor's grammar (vscode-extension/syntaxes/maxon.tmLanguage.json). Regenerate with `.\tools\gate.ps1 generate`
// after editing it.
//
// Layout is not in the grammar's rules but in the lexer's: a newline ends a line of code unless a `(`, `[` or `{` is open
// that closes later in the file, where it is whitespace (the lines of a `match` or a block `otherwise` written inside
// brackets are the exception, and keep their line ends), and `//` and `/* */` comments are whitespace wherever they stand.
// A line that begins with `requires`, or with `has` and a name, one tab deeper than the line before, continues that line,
// which a blank line then sets apart from what follows (the parser's endsHeader).
//
// The notation is a subset of ANTLR 4. What each construct means here:
//
//   x=elem, x+=elem    A field of the node being built. Its type follows from the element: a node rule gives a
//                      pointer to its node, a set rule its interface, a helper rule its return type, a token or
//                      a group of literals its text, and a single literal a bool that says whether it was present.
//                      += appends to a slice.
//   node rule          A rule with no alternative labels and no `returns` builds the node of its capitalized name.
//   set rule           A rule whose alternatives are each a single node or set rule, or carry `# Node`, is a
//                      closed set of nodes: the AST interface of its capitalized name, with a visitor per set.
//                      A left-recursive set rule is an operator expression: earlier operator alternatives bind
//                      tighter, and `<assoc=right>` makes one right-associative.
//   helper rule        A rule with `returns [Type name]` assigns its labels to that value and returns it.
//   word rule          A rule that another refers to, of two or more alternatives that are each one literal or token with
//                      no label, is no node: a reference to it is read as the group of its alternatives, or where it is
//                      an alternative of a group, as those alternatives of that group. The parser's is<Name> tests whether
//                      it takes a token's kind.
//   rule builds Node   A second way to write the node of another rule, where a context takes a different form of it:
//                      the rule parses into that node, and its labels are fields of it.
//   Keyword            In a group, every keyword of the grammar not named in it: (Name | Keyword) is any word.
//   ~'word'            In a group that holds Keyword, leaves that keyword out of it: (Name | Keyword | ~'end').
//   @ast::Node {...}   Fields of a node that parsing does not set, written `Name Type` or `Name Type = initial`;
//                      a field with a label's name gives that label its type instead. @ast::SetBase holds the
//                      fields every member of the set shares. A token label whose field is not a string is
//                      converted by the hand-written parser method <node><Field>(Token), or by the one its line
//                      names, written `Name Type by method`, where nodes share a conversion.
//   @ast::Structs {...} The nodes that are Go structs, which are the declarations: later phases fill in their
//                      semantic fields and other modules read them. Every other node is a record in its module's
//                      tree (ast.Tree): a kind, flags, a small field, where it starts and two words, with the rest
//                      of its fields in a block of the tree's list array. A record holds flags, the offsets of
//                      names, labels and strings in the module's text, integers that fit 64 bits, what a float's
//                      text is read as, the numbers of
//                      other records, and lists of them; a field of the type Word is one 32-bit word that the
//                      hand-written conversion makes of a token. Code reads a record through a view of its type
//                      (`ast.IfStmt`), which has an accessor for each field, and a set of records is a view that
//                      knows its node's kind. A struct holds views, never a pointer to a record. A field that holds
//                      a name or a label has the getter of its text and that of its reference where
//                      tools/gen/grammar/helpers.txt asks for them.
//   /** text */        Describes the rule or token after it in syntax errors: "expected a statement", and in
//                      the lexer's error for input that stops partway through it: "incomplete label".
//   Token : regex ;    A token rule: literals, [sets] with ranges, ~ to negate a set or one character, . for any
//                      byte, groups, and ? * +. `-> skip` drops what it matches; `-> scan` has the DFA match only
//                      what starts the token, the single bytes its rule opens with or else its first byte, and the
//                      hand-written lexer read the rest: by its method scan<Token>, for a token that is not regular,
//                      or where it drops a skipped one. `-> noSpaceBefore`, `-> noSpaceAfter` and `-> noSpace` join the
//                      token to its neighbours wherever it appears.
//   ^x, x^             Join a literal or token to the one before or after it, here only: a call's `^'('`.
//   x=elem{name}       An action: the hand-written parser method name takes the token the label stores before it is
//                      stored, and may refuse it, as `declares` refuses a name that no declaration may take. After a
//                      rule it is called once the rule is parsed: with the rule's node in an alternative that builds no
//                      node, as `grouped` records the parentheses an expression is written in, and with nothing elsewhere. After a
//                      labelled rule, `x=rule{name(field)}` calls it with the value the label stores and the field of the
//                      struct node being built that it sets, as `namesCase` gives a case the name of the literal that stands for it,
//                      or, where the field is the label's own, with the field alone, to rewrite what was stored.
//   {name}?           A predicate: at the start of the only alternative of an optional group, the group is entered only where the
//                      hand-written parser method name is also true, as `atHandlerBinding` decides what the tokens cannot; at the
//                      start of an alternative of a set rule, that alternative is chosen only where it is true, and it does not
//                      shadow a later alternative that starts as it does, as `atTuple` tells a tuple from a parenthesis.
//                      The same holds for an alternative of a group of several alternatives, as `atStaticLet` tells a `static let` from
//                      a `static function`, and of a helper rule, as `atAssignment` tells an assignment from an expression statement.
//                      After the operator of an operator alternative a predicate is a guard: the operator starts a tail only where it
//                      is true, as `notFallthrough` keeps the `and` of `and fallthrough` out of an expression.
//
// Lookahead is one token, or two where one does not decide; where two alternatives share a leading rule, it is
// parsed once and the token after it decides. Otherwise the earlier alternative wins, as in ANTLR.
//
// The lexer takes the longest match at each position, a keyword before a token rule and an earlier token rule
// before a later one. It never backs off to a shorter match: input that stops partway through a token is an error.
// A parse that recovers from syntax errors goes on past such an error: what the line holds from there is one Refused
// token, which no rule accepts.
//
// The compiler requires only indentation, one statement per line, labels, directives at the start of their line, and
// the encoding rules; layout is what `maxon fmt` writes. A line is indented with one tab per level; the lexer makes
// the line after a deeper one start with Indent, and a shallower one with a Dedent per level, which the rules below
// place. The formatter writes tokens on a line separated by one space, or none where a join says so. A comment is a //
// line indented like the line after it, or follows code after one space. One blank line separates top-level
// declarations, and one comes before each method or static function of a type, an enum or a union that is not the
// first line of its body (an interface's signatures have none between them); there are no others.

grammar Maxon;

tokens { FileEnd, /** an indented line */ Indent, /** the end of the indented lines */ Dedent, /** a line that the lexer refused */ Refused }

// Declarations

@ast::Structs {
	FuncDecl ConstDecl TypeDecl EnumDecl UnionDecl AliasDecl InterfaceDecl ExtensionDecl
	Param FieldDecl EnumCaseDecl UnionCaseDecl Bound TypeParam Constraint FuncSig
}

// The name of a value: a local's, a constant's, a field's, a binding's of a loop, an arm or a handler. 'from' and 'to'
// have a meaning of their own only in a 'Type from literal' and in a range. A function, a parameter, a payload, a case,
// a member after '.' and an argument's label take any keyword.
valueName
    : Name
    | 'from'
    | 'to'
    ;

/** a declaration */
decl
    : funcDecl
    | constDecl
    | {atTypeDeclaration}? typeDeclNode
    | extensionDecl
    ;

@ast::DeclBase {
	Ordinal uint32
	Name string
	Visibility string
	Module *Module
}

/** a type declaration */
typeDeclNode
    : typeDecl
    | enumDecl
    | unionDecl
    | aliasDecl
    | interfaceDecl
    ;

@ast::TypeDeclNodeBase {
	Ty Ty
}

// The `end` that closes a block, a node whether or not it names a label. A declaration's nodes are those from its own up to
// this one.
blockEnd
    : 'end'
    ;

// A test is a declaration of a file of tests: its name is a prose phrase in quotes, which the end label repeats. `test` is a word of
// the language only where a declaration starts and a quoted name follows.
testDecl builds FuncDecl
    : Name testName=(Label | TestName) (requires+=requiresStmt)* body=funcBody closer=blockEnd end=endLabel?
    ;

// `returns borrowed T` gives a place of type T that the function borrows from its parameters instead of a value it makes.
// `borrowed` is a word only between `returns` and a type, so it stays a name everywhere else. A function's name, as a
// parameter's, may be any keyword, since nothing else stands there. A message of a service may say
// `has backlogPolicy T`, the backlog policy of its kind, or `has backlogPolicy self.field`, a policy with state that a field
// of the service holds (docs/SUBSET.md, "Backlog policies"); the checker refuses another word after `has`.
funcDecl
    : visibility=('export' | 'public')? isStatic='static'? 'function' name=(Name | Keyword){declares}
      ^'(' ( receiver=('mutates' | 'consumes' | 'destructs') 'self' (',' params+=param)*
          | params+=param (',' params+=param)*
          )?
      ')' typeParams=usesClause? ('returns' ({atBorrowedResult}? resultMode=Name)? returns=typeRef)? ('throws' throws=typeRef)? where=whereClause?
      ({atHasClause}? Name{clause} clauseWord=Name (policyOfSelf='self' ^'.' policyField=Name | policy=typeRef))? (requires+=requiresStmt)*
      body=funcBody
      closer=blockEnd end=endLabel? ({atUnrun}? unrun+=unrunDecl)?
    ;

// The second body of a message of a service whose stop policy is `Discard`, `end 'write' unrun 'dropped'` ...
// `end 'dropped'`, which runs in place of the first where the service's end drops the message, with the message's
// parameters, which it owns. `unrun` is a word only there.
unrunDecl builds FuncDecl
    : Name unrunLabel=Label (requires+=requiresStmt)* body=funcBody closer=blockEnd end=endLabel?
    ;

@ast::FuncDecl {
	Intrinsic Intrinsic
	Owner NominalTy
	Generics []*TypeParamTy
	Bounds []ParamBound
	Generic *FuncDecl
	TypeArgs []Ty
	Instances *InstanceTable
	Uses []CallUse
	LinkName string

	Pass Passing
	ParamTypes []Ty
	ParamLocals []LocalID
	ReturnType Ty = VoidTy
	ErrorType Ty
	SelfLocal *Local
	Locals []*Local
}

// `lazy` before a parameter's name makes the argument an expression of the caller that runs only where the callee reads
// the parameter (docs/SUBSET.md, "Lazy parameters"). It is a word only there, before another name, so it stays a name everywhere
// else, and it stands in place of a convention, since what a read gives is lent as a `let` parameter's value is.
/** a parameter */
param
    : ({atLazy}? lazy=Name | convention=('mutates' | 'consumes'))? name=(Name | '_' | Keyword){declaresParam} type=typeRef? ('=' default=expr)?
    ;

// A payload of a union case is a parameter that `let` does not name: every payload is a `let` already, as maxon's parser has it.
/** a payload */
payload builds Param
    : convention=('mutates' | 'consumes')? name=(Name | '_' | Keyword | ~'let'){declares} type=typeRef ('=' default=expr)?
    ;

constDecl
    : visibility=('export' | 'public')? 'let' name=valueName{initializes} '=' value=expr{initialized}
    ;

@ast::ConstDecl {
	Type Ty
	Low I128
	High I128
}

// A `service` has the body of a type, and its export and public instance methods are its messages by declaration, where `self.handle` and
// `reply.later()` are written (docs/SUBSET.md, "Services"). It is a reserved word, so no module is named `service`.
// A service's `has stopPolicy T`, or `has stopPolicy self.field` with a policy that a field of the service holds, declares
// what a stop does with the messages still queued (docs/SUBSET.md, "Stops").
// A foreign type is a C library, which the compiler runs in a worker process: each function marked `foreign` names a C
// function of it, and the library's name is the constant of the clause `has library`. `foreign` is a word only before
// `type`, `function` and `pointer`, and `library` only in that clause.
// A foreign pointer is the type of a pointer that C functions give, one line with no body and no `end`. `pointer` is a word
// only after `foreign`.
typeDecl
    : {atForeignType}? visibility=('export' | 'public')? foreignWord=Name 'type' name=Name{declares} typeParams=usesClause? Name{namesHas} libraryWord=Name{namesLibrary} library=expr Newline{opensMembers}
      (Indent{passesMembers} ((aliases+=aliasDecl | fields+=fieldDecl | {atStaticLet}? statics+=staticLetDecl | methods+=funcDecl | {atForeignFunc}? methods+=foreignFuncDecl) Newline{endsBodiless})+ Dedent)?
      closer=blockEnd end=endLabel?
    | {atForeignPointer}? visibility=('export' | 'public')? foreignWord=Name pointerWord=Name name=Name{declares}
    | visibility=('export' | 'public')? ('type' | isService='service') name=Name{declares} ('is' noncopyable='noncopyable')? typeParams=usesClause? conforms=conformsClause? where=whereClause?
      ({atServiceHas}? Name{clause} clauseWord=Name (policyOfSelf='self' ^'.' policyField=Name | policy=typeRef))? Newline{opensMembers}
      (Indent{passesMembers} ((aliases+=aliasDecl | fields+=fieldDecl | {atStaticLet}? statics+=staticLetDecl | methods+=funcDecl) Newline{passesMembers})+ Dedent)?
      closer=blockEnd end=endLabel?
    ;

// A function of a foreign type, which names a C function of its library and has no body and no `end`. Its `has symbol` names
// that function where the program calls it by another name. `symbol` is a word only there.
foreignFuncDecl builds FuncDecl
    : visibility=('export' | 'public')? foreignWord=Name 'function' name=(Name | Keyword){declares}
      ^'(' (params+=param (',' params+=param)*)? ')' ('returns' returns=typeRef)?
      ({atHasClause}? Name{clause} Name{namesSymbol} symbol=strLit{endsSymbol})?
    ;

// A static let is one constant of its type, which the rest of the program names as Type.name.
staticLetDecl builds ConstDecl
    : visibility=('export' | 'public')? 'static' 'let' name=valueName{initializes} '=' value=expr{initialized}
    ;

fieldDecl
    : visibility=('export' | 'public')? ('let' | isVar='var') name=valueName{declares} ('as' type=typeRef | '=' default=expr)
    ;

// An extension adds methods, static lets, typealiases and conformances to a type another declaration names: a type, an enum,
// a union, a built-in generic type, String, bool or the integers (`extension int`), or methods to every type that implements
// an interface. It names the type alone, by its name, as every instance of a generic type is extended at once; a `where`
// makes its methods those of the instances whose type arguments meet it.
extensionDecl
    : visibility=('export' | 'public')? 'extension' (isInt='int' | target=extendedName) conforms=conformsClause? where=whereClause? Newline{opensMembers}
      (Indent{passesMembers} ((aliases+=aliasDecl | {atStaticLet}? statics+=staticLetDecl | methods+=funcDecl) Newline{passesMembers})+ Dedent)?
      closer=blockEnd end=endLabel?
    ;

extendedName builds TypeRef
    : (qualifier+=(Name | 'export') '.')* name=Name
    ;

enumDecl
    : visibility=('export' | 'public')? 'enum' name=Name{declares} conforms=conformsClause? Newline{opensMembers}
      (Indent{passesMembers} (({atCaseName}? cases+=enumCaseDecl | {atStaticLet}? statics+=staticLetDecl | methods+=funcDecl) Newline{passesMembers})+ Dedent)?
      closer=blockEnd end=endLabel?
    ;

// A case is named by a name, or by the literal that is its raw value standing alone: the literal's text is the name.
enumCaseDecl
    : name=(Name | Keyword){declares} ('=' raw=expr)?
    | raw=caseLiteral{namesCase(name)}
    ;

unionDecl
    : visibility=('export' | 'public')? 'union' name=Name{declares} ('is' noncopyable='noncopyable')? typeParams=usesClause? conforms=conformsClause? where=whereClause? Newline{opensMembers}
      (Indent{passesMembers} (({atCaseName}? cases+=unionCaseDecl | {atStaticLet}? statics+=staticLetDecl | methods+=funcDecl) Newline{passesMembers})+ Dedent)?
      closer=blockEnd end=endLabel?
    ;

unionCaseDecl
    : name=(Name | Keyword){declares} (^'(' (fields+=payload (',' fields+=payload)*)? ')')? ('=' raw=expr)?
    | raw=caseLiteral{namesCase(name)}
    ;

/** a case named by its raw value */
caseLiteral returns [Expr value]
    : value=strLit
    | value=charLit
    ;

aliasDecl
    : visibility=('export' | 'public')? 'typealias' name=Name{declares} '='
      ( ('int' | number=Name) ^'(' low=bound ((inclusive='to' | 'upto') high=bound)? ')' ('implements' parent=typeRef)?
      | fn=funcType
      | instance=aliasInstance
      )
    ;

// A function type, which only a typealias names. `mutates captures` is maxon's: a value of it may write what it captured,
// where `captures` is a word only there.
funcType
    : 'function' ^'(' (params+=funcTypeParam (',' params+=funcTypeParam)*)? ')' ('returns' returns=typeRef)? ({atMutatesCaptures}? 'mutates' captures=Name)?
    ;

funcTypeParam
    : convention=('mutates' | 'consumes')? type=typeRef
    ;

// A typealias takes its type arguments as a bare list, which a type elsewhere cannot because the comma would end the
// list that holds it.
aliasInstance builds TypeRef
    : (qualifier+=(Name | 'export') '.')* name=(Name | 'Self') ('with' count=typeCount? typeArgs=aliasTypeArgs)?
    | isTuple='(' elems+=typeRef (',' elems+=typeRef)+ ')'
    ;

// A parenthesized list is the arguments, so a tuple that is one argument is written with its own parentheses inside.
aliasTypeArgs returns [[]*TypeRef args]
    : '(' args+=typeRef (',' args+=typeRef)* ')'
    | args+=typeRef (',' args+=typeRef)*
    ;

/** a range bound */
bound
    : negative='-'^? (value=Integer | real=FloatNumber | sized=Name '.' limit=Name)
    ;

@ast::Bound {
	Value I128
	Real FloatReading
}

// A type takes no capability word before it: `mutable Box` is refused at `mutable`, where `mutable` alone and `mutable.Box`
// name a type.
/** a type */
typeRef
    : ( {atTypeName}? (qualifier+=(Name | 'export') '.')* name=(Name | 'Self' | 'int') ('with' count=typeCount? ('(' typeArgs+=typeRef (',' typeArgs+=typeRef)* ')' | typeArgs+=typeRef))?
      | isTuple='(' elems+=typeRef (',' elems+=typeRef)+ ')'
      )
    ;

@ast::TypeRef {
	TypeArgs []*TypeRef
}

// The count of a fixed-size type, `FixedArray with 3 Int`: an integer literal, which the checker holds to; a negative one
// parses so that the checker can say why it is not a count.
/** a count */
typeCount
    : negative='-'^? value=Integer
    ;

@ast::TypeCount {
	Value I128
}

// A comma may close the list, as maxon's reading of `uses` stops at the first word that is no name: `uses T, returns T`.
usesClause returns [[]*TypeParam params]
    : 'uses' params+=typeParam (',' params+=typeParam)* ','?
    ;

typeParam
    : name=Name{declares}
    ;

@ast::TypeParam {
	Ty *TypeParamTy
}

whereClause returns [[]*Constraint constraints]
    : 'where' constraints+=constraint (',' constraints+=constraint)*
    ;

/** a constraint */
constraint
    : param=Name 'implements' bounds+=typeRef ('and' bounds+=typeRef)*
    ;

conformsClause returns [[]*TypeRef interfaces]
    : 'implements' interfaces+=typeRef (',' interfaces+=typeRef)*
    ;

// The interfaces an interface extends, whose requirements it has too.
extendsClause returns [[]*TypeRef interfaces]
    : 'extends' interfaces+=typeRef (',' interfaces+=typeRef)*
    ;

// 'requires service' says that each method which meets one of the interface's requirements meets the rules of a message
// of a service that a source outside the program feeds (docs/SUBSET.md, "Services"), so a message may call it through a value of
// the interface. It does not make the type that implements the interface a service.
interfaceDecl
    : visibility=('export' | 'public')? 'interface' name=Name{declares} (typeParams=usesClause parents=extendsClause? | parents=extendsClause typeParams=usesClause?)? where=whereClause? ('requires'{clause} requiresService='service')? Newline{opensMembers}
      (Indent{passesMembers} (aliases+=aliasDecl Newline{passesMembers} | methods+=funcSig)+ Dedent)?
      closer=blockEnd end=endLabel?
    ;

// A requirement has no body: its preconditions, which every method that meets it inherits, end its header.
funcSig
    : isStatic='static'? 'function' name=(Name | Keyword){declares}
      ^'(' ( receiver=('mutates' | 'consumes' | 'destructs') 'self' (',' params+=param)*
          | params+=param (',' params+=param)*
          )?
      ')' ('returns' ({atBorrowedResult}? resultMode=Name)? returns=typeRef)? ('throws' throws=typeRef)? (requires+=requiresStmt)* Newline{endsBodiless}
    ;

@ast::FuncSig {
	Pass Passing
	ReturnType Ty = VoidTy
	ErrorType Ty
}

endLabel
    : name=(Label | TestName)
    ;

// Statements

/** a block of statements */
block returns [[]Stmt stmts]
    : Newline{endsHeader} Indent (stmts+=stmt Newline)+ Dedent
    ;

// A function's body may hold no statement; every other block must (E3082, which the parser reports where it expects the indented line).
funcBody returns [[]Stmt stmts]
    : Newline{endsHeader} ({readsBody}? Indent (stmts+=stmt Newline)+ Dedent)?
    ;

/** a statement */
stmt
    : destructStmt
    | letStmt
    | discardStmt
    | {atIfTry}? ifTryStmt
    | {atLineIf}? ifLineStmt
    | ifStmt
    | whileStmt
    | forStmt
    | matchStmt
    | {atTryBlock}? tryStmt
    | throwStmt
    | returnStmt
    | breakStmt
    | continueStmt
    | {atTupleAssignment}? tupleAssignStmt
    | assignStmt
    | exprStmt
    ;

letStmt
    : ( 'let' name=valueName{declares} '=' init=expr
      | isVar='var' name=valueName{declares} ('=' init=expr | 'as' type=typeRef)
      )
    ;

// A destructuring declaration binds each element of a tuple to a name; _ discards one.
destructStmt
    : ('let' | isVar='var') '(' names+=bindName (',' names+=bindName)+ ')' '=' init=expr
    ;

// bindName is a name that a destructuring or a loop over tuples declares; _ declares none.
bindName
    : name=(valueName | '_'){declares}
    ;

// A tuple assignment gives each element of a tuple to a target: an existing var, a new let or var, or _.
tupleAssignStmt
    : '(' targets+=assignTarget (',' targets+=assignTarget)+ ')' '=' value=expr
    ;

assignTarget
    : (isLet='let' | isVar='var') name=(valueName | '_'){declares}
    | name=(valueName | '_')
    ;

discardStmt
    : '_' '=' value=expr
    ;

assignStmt
    : target=expr '=' value=expr
    ;

exprStmt
    : e=expr
    ;

// Diverges is whether the statement is a call that never comes back: of a function that never does, or, under a
// try that passes its failure on, of one that can only throw (FuncEntry.diverges, alwaysThrows). The check of the body sets
// it, once it knows the call's function, so that the statement ends its block as a panic does.
@ast::ExprStmt {
	E Expr
	Diverges bool
}

ifStmt
    : 'if' cond=expr label=Label
      then=block
      closer=blockEnd end=endLabel?
      ( hasElse='else'
        ( else+=ifTryStmt
        | else+=ifStmt
        | elseLabel=Label else=block elseCloser=blockEnd elseEnd=endLabel?
        )
      )?
    ;

@ast::IfStmt {
	Then []Stmt
	Else []Stmt
}

// A single-line if is an if whose block is one simple statement, on the line of its condition, with no label, end or else
// (docs/DIFFERENCES.md, "Where it differs from Maxon"). The `then` on the if's line tells it from the block form.
ifLineStmt builds IfStmt
    : 'if' cond=expr isLine='then' then+=lineStmt
    ;

/** a statement that is not a declaration or a block */
lineStmt returns [Stmt stmt]
    : stmt=throwStmt
    | stmt=returnStmt
    | stmt=breakStmt
    | stmt=continueStmt
    | stmt=discardStmt
    | {atAssignment}? stmt=assignStmt
    | {atExpressionStatement}? stmt=exprStmt
    ;

// A conditional try runs its block only when its call succeeds, binding the result (_ binds none and drops it), and its else
// block only when the call fails, naming the error. Its else may be another if, which a plain if's may be too.
ifTryStmt
    : 'if' ('let' name=(valueName | '_'){declares} '=' | isVar='var' name=(valueName | '_'){declares} '=')? 'try' call=expr label=Label
      then=block
      closer=blockEnd end=endLabel?
      ( hasElse='else'
        ( else+=ifTryStmt
        | else+=ifStmt
        | ('(' errName=valueName{declares} ')')? elseLabel=Label else=block elseCloser=blockEnd elseEnd=endLabel?
        )
      )?
    ;

@ast::IfTryStmt {
	Else []Stmt
}

// A function's precondition: a clause at the end of its header, a comparison of its parameters, their fields and counts, and
// constants, which every call proves and the body knows (docs/SUBSET.md, "A function may state preconditions"). A line that
// begins with `requires` continues the line before it (the lexer), so a clause stands on the header's line or below it.
requiresStmt
    : 'requires'{clause} cond=expr
    ;

// A while loop's invariant, after 'requires', holds where the loop is entered and wherever an iteration goes back to the
// top, which the range analysis proves; inside the body and after the loop it is known.
whileStmt
    : 'while' cond=expr ('requires'{clause} invariant=expr)? label=Label
      body=block
      closer=blockEnd end=endLabel?
    ;

// A parallel loop, `parallel i in a upto b 'l'`, runs its body once for each index of a range or each element of an array, on
// every processor, the body reading what it does not declare and changing only the element it is lent. It shares the for
// statement's node, told apart by isParallel; a `for` after the keyword, its first spelling, is a syntax error. A parallel loop
// may say `has workers n` before its label, which a plain for may not. `for mutates x in xs` lends each
// element of an array the function may change to the variable to change, where a plain for lends it read-only.
forStmt
    : (isParallel='parallel' | 'for' isMutates='mutates'?) (var=(valueName | '_'){declares} | '(' vars+=bindName (',' vars+=bindName)+ ')') 'in' from=expr ((inclusive='to' | 'upto') to=expr)? ({atLoopHas}? settings+=loopSetting)? label=Label
      body=block
      closer=blockEnd end=endLabel?
    ;

// A loop setting, `has workers n`: at most `n` of the loop's chunks run at once. The operand is evaluated once, before the
// loop; the checker knows the words.
loopSetting
    : Name{clause} name=Name value=expr
    ;

// A try block's handler is a block, or maxon's terminal `otherwise panic("...")` or `otherwise throws E.x`, which is the one
// statement of its handler.
tryStmt
    : 'try' label=Label
      body=block
      closer=blockEnd end=endLabel?
      ( hasOtherwise='otherwise' ('(' binding=valueName{declares} ')')?
        ( handlerLabel=Label
          handler=block
          handlerCloser=blockEnd handlerEnd=endLabel?
        | handler+=terminalPanic
        | handler+=throwsArm
        )
      )?
    ;

terminalPanic builds ExprStmt
    : e=panicExpr
    ;

@ast::TryStmt {
	Handler []Stmt
}

// A try expression's block handler: its error is named by the parenthesized name before the label, which parses as the expression of `value`.
handlerBlock
    : label=Label{declaresHandled}
      body=block
      closer=blockEnd end=endLabel?
    ;

throwStmt
    : 'throw' value=expr
    ;

returnStmt
    : 'return'{leavesFunction} value=expr?
    ;

breakStmt
    : 'break' label=Label?
    ;

continueStmt
    : 'continue' label=Label?
    ;

matchStmt
    : match=matchCore
    ;

// Match

matchCore
    : 'match' consumes='consumes'? subject=expr label=Label Newline
      (Indent (arms+=matchArm Newline)+ Dedent)?
      closer=blockEnd end=endLabel?
    ;

/** a match arm */
matchArm
    : ( isDefault='default'
      | patterns+=pattern ('or' Newline patterns+=pattern)*
      )
      ( 'then' action=stmt (falls='and' 'fallthrough')?
      | gives='gives' value=expr
      | value=panicExpr
      | action=throwsArm
      )
    ;

// 'default throws E' is the statement 'throw E' as the whole of an arm, which leaves a match expression as a panic does.
throwsArm builds ThrowStmt
    : 'throws' value=expr
    ;

@ast::MatchArm {
	Value Expr
	Action Stmt
}

/** a pattern */
// A range pattern may be open at one end, maxon's `min to x`, `min upto x` and `x to max`: `min` and `max` are words only
// there, so they stay names everywhere else, and the open end is the subject type's own bound.
pattern
    : {atOpenLow}? openLow=Name (inclusive='to' | 'upto') high=patternValue
    | {atPatternCase}? caseName=(Name | Keyword | ~'true' | ~'false' | ~'default') ('.' member=(Name | Keyword))? (hasBindings=^'(' (bindings+=patternBinding (',' bindings+=patternBinding)*)? ')')?
    | value=patternValue ((inclusive='to' | 'upto') ({atOpenHigh}? openHigh=Name | high=patternValue))?
    ;

// A name that an arm binds a payload to; _ binds none. `mutates name` lends the payload to the name to change, in place.
patternBinding
    : isMutates='mutates' name=valueName{declares}
    | name=(valueName | '_'){declares}
    ;

/** a literal pattern */
patternValue returns [Expr value]
    : value=intLit
    | value=floatLit
    | value=strLit
    | value=boolLit
    | value=charLit
    ;

// Expressions

/** an expression */
expr
    : intLit
    | floatLit
    | strLit
    | byteStrLit
    | boolLit
    | charLit
    | structLitExpr
    | collectionLitExpr
    | selfExpr
    | {atSpawn}? spawnExpr
    | {atNameRead}? nameExpr
    | panicExpr
    | matchExpr
    | closureExpr
    | typeQueryExpr
    | {atTuple}? tupleExpr
    | '(' expr{grouped} ')'
    | obj=expr '.' name=(Name | Integer | Keyword)                   # MemberExpr
    | callee=expr ^'(' (args+=arg (',' args+=arg)*)? ')'               # CallExpr
    | head=expr 'from' value=expr                                    # FromExpr
    | {notNegated}? op=('-'^ | 'not') e=expr                         # UnaryExpr
    // An async call starts a direct call as a coroutine of the caller's strand and gives its promise, which an await waits for.
    | 'async' call=expr                                              # AsyncExpr
    | 'await' e=expr                                                 # AwaitExpr
    | e=expr 'as' target=typeRef                                     # CastExpr
    | l=expr op=('*' | '/' | 'mod') r=expr                           # BinaryExpr
    | l=expr op=('+' | '-') r=expr                                   # BinaryExpr
    | l=expr op=('shl' | 'shr') r=expr                               # BinaryExpr
    | l=expr op=('==' | '!=' | '<' | '<=' | '>' | '>=') r=expr       # BinaryExpr
    | l=expr op='and' {notFallthrough}? r=expr                       # BinaryExpr
    | l=expr op='xor' r=expr                                         # BinaryExpr
    | l=expr op='or' r=expr                                          # BinaryExpr
    // A range value, the library's Range or OpenRange, everywhere but at the top of a for header, which reads the operator.
    | low=expr (inclusive='to' | 'upto') {rangeIsValue}? high=expr  # RangeExpr
    | <assoc=right> then=expr 'if' cond=expr 'else' else=expr        # CondExpr
    | 'try' e=expr ('otherwise' (ignore='ignore' | handler=handlerBlock | ret=returnStmt | brk=breakStmt | cont=continueStmt | thr=throwStmt | value=expr ({atHandlerBinding}? handler=handlerBlock)?))? # TryExpr
    ;

@ast::BinaryExpr {
	Op string
}

/** an integer */
intLit
    : negative='-'^? magnitude=Integer
    ;

@ast::IntLit {
	Magnitude I128
}

/** a float */
floatLit
    : negative='-'^? magnitude=FloatNumber
    ;

@ast::FloatLit {
	Magnitude FloatReading
}

strLit
    : parts=String
    ;

@ast::StrLit {
	Parts Word
}

// A byte string's text is one byte to each character, so it has no interpolation.
byteStrLit
    : parts=ByteString
    ;

@ast::ByteStrLit {
	Parts Word by strLitParts
}

boolLit
    : value='true'
    | 'false'
    ;

// A character literal is one grapheme cluster in single quotes, which lexes as a label or a test name does: an operand is a
// character, and a label or a test name only stands where no operand can, as maxon's one token is read by its place.
charLit
    : parts=(Label | TestName)
    ;

@ast::CharLit {
	Parts Word
}

// 'export' is a name only as the start of a qualified name, where it is the root module, and 'int' only as the head of
// one, where it names the type of an integer's static functions. A function or a parameter named by a keyword is read
// through it, but a keyword that starts an expression keeps that meaning at the start of an operand, and a bare `while`,
// `for` or `end` is never read there (expected refuses it, as maxon does): a reader could not tell it from block structure. `Self`
// is the type, read only before the `.` of a member, as maxon reads it (readsName).
nameExpr
    : name=(Name | 'Self' | 'export' | 'int' | Keyword | ~'true' | ~'false' | ~'self' | ~'panic' | ~'match' | ~'function' | ~'sizeof' | ~'countof'
      | ~'not' | ~'async' | ~'await' | ~'try' | ~'while' | ~'for' | ~'parallel' | ~'end'){readsName}
    ;

selfExpr
    : 'self'
    ;

// A tuple has at least two elements: (a) is only a parenthesized expression.
tupleExpr
    : '(' elems+=expr (',' elems+=expr)+ ')'
    ;

structLitExpr
    : typeName=(Name | 'Self') '{' (fields+=structField (',' fields+=structField)*)? '}'
    ;

structField
    : name=valueName ':' value=expr
    ;

// An array literal [a, b] or a map literal [k: v, k: v]: the first element's following token says which. The empty [] parses
// so that the checker can say why it has no type.
collectionLitExpr
    : '[' (elems+=expr (':' values+=expr (',' elems+=expr ':' values+=expr)* | (',' elems+=expr)*))? ']'
    ;

/** an argument */
arg
    : (label=(Name | Keyword) ':')? value=expr
    ;

// A spawn starts a service of the type whose static factory the call names, and gives its handle. `spawn` is a word only
// where a spawn starts (the parser's atSpawn), so it stays a name everywhere else.
spawnExpr
    : spawn=Name call=expr
    ;

panicExpr
    : 'panic' ^'(' message=strLit ')'
    ;

matchExpr
    : match=matchCore
    ;

// sizeof(T) is the size of a value of a type in bytes and countof(T) the count of elements a fixed-size type holds, both
// constants of the type.
typeQueryExpr
    : op=('sizeof' | 'countof') ^'(' type=typeRef ')'
    ;

// A closure: an anonymous function whose body is one expression, which its call returns.
closureExpr
    : 'function' ^'(' (params+=closureParam (',' params+=closureParam)*)? ')' ('returns' returns=typeRef)? 'gives'{entersClosure} body+=closureBody{leavesClosure}
    ;

/** a closure parameter */
closureParam
    : convention=('mutates' | 'consumes')? name=(Name | '_' | Keyword){declaresParam} type=typeRef?
    ;

closureBody builds ReturnStmt
    : value=expr
    ;

// Tokens. The token rules below and the keywords the rules above use compile into one DFA (tokens_gen.maxon).

/** a name */
Name : [A-Za-z_] [A-Za-z0-9_]* ;

/** an integer */
Integer
    : [0-9] [0-9_]*
    | '0x' [0-9A-Fa-f] [0-9A-Fa-f_]*
    | '0b' [01] [01_]*
    | '0o' [0-7] [0-7_]*
    ;

/** a float */
FloatNumber : [0-9] [0-9_]* '.' [0-9] [0-9_]* ([eE] [+\-]? [0-9]+)? ;

/** a string */
String : '"' (~["\\{}\n] | '\\' . | '{' ~[}\n]* '}')* '"' -> scan ;

/** a byte string */
ByteString : 'b"' (~["\\] | '\\' .)* '"' -> scan ;

/** a label */
Label : '\'' [A-Za-z_\-] [A-Za-z0-9_\-]* '\'' ;

/** a test name */
TestName : '\'' (~['\\\n] | '\\' ~[\n])* '\'' ;

/** a directive */
HashIf : '#if' ;

/** a directive */
HashElse : '#else' ;

/** a directive */
HashElseif : '#elseif' ;

/** a directive */
HashEndif : '#endif' ;

/** the end of the line */
Newline : '\n' ;

Whitespace : [ \t\r]+ -> skip ;

/** a comment */
LineComment : '//' ~[\n]* -> skip, scan ;

/** a block comment */
BlockComment : '/*' (~'*' | '*'+ ~[*/])* '*'+ '/' -> skip ;

LParen : '(' -> noSpaceAfter ;
RParen : ')' -> noSpaceBefore ;
LBrace : '{' -> noSpace ;
RBrace : '}' -> noSpaceBefore ;
Comma : ',' -> noSpaceBefore ;
Colon : ':' -> noSpaceBefore ;
Dot : '.' -> noSpace ;
LBracket : '[' -> noSpaceAfter ;
RBracket : ']' -> noSpaceBefore ;
Plus : '+' ;
Minus : '-' ;
Star : '*' ;
Slash : '/' ;
Assign : '=' ;
EqEq : '==' ;
NotEq : '!=' ;
Lt : '<' ;
Le : '<=' ;
Gt : '>' ;
Ge : '>=' ;
