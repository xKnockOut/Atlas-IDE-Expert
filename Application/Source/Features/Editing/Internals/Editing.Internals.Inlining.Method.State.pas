/// <summary>„Methode einbetten“: Arbeitsstand von TMethodInliner – Texte der Unit, Felder und Methodentext mit
/// Ersetzungen.</summary>
/// <remarks>
/// „Methode einbetten“ (#103, Teil A): Arbeitsstand von TMethodInliner – Texte der Unit, Felder und der
/// Methodentext mit den Ersetzungen. Die Prüfungen stehen in Editing.Internals.Inlining.Method.Checks, die Umformung in
/// Editing.Internals.Inlining.Method.Rewrite (#3096).</remarks>
unit Editing.Internals.Inlining.Method.State;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Pascal.RoutineLocals,
  Atlas.Common.Localization.Texts,
  Editing.Internals.Inlining.Types;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TInliningMethodText = (NoSyntaxTree, NoCall, ConstructorsAndDestructors, TheBodyBelongsToAnother, NoBody,
    NestedRoutinesOrLocalTypes, TheReceiverIsNotA, MethodWithoutReceiver, TheCallIsInA, TheCallIsInAn,
    CannotBeInlinedAtThis, TheOrderOfTheCalls, ResultIsSetInA, SyntaxErrorInTheMethod, ResultIsReadBeforeIt, Unknown,
    IsNotVisibleAtThe, TheResultTypeMeansSomething, TheDefaultValueOfMeans, TheArgumentForIsNot,
    TheTypeOfMeansSomething, InlineMethod, InlineRoutine, GenericMethod, AnonymousMethodInTheBody,
    ProcedureInTheExpression, TooManyArguments, TooFewArguments, ExitInTheMiddleOf, MeansSomethingDifferentAtThe,
    ATypeMeansSomethingDifferent, Recursive, Labels, SeveralExit, UntypedParameter);

const
  cTexts: array[TInliningMethodText] of TAtlasText = (
    (De: 'kein Syntaxbaum'; En: 'no syntax tree'),
    (De: 'kein Aufruf'; En: 'no call'),
    (De: 'Konstruktoren und Destruktoren'; En: 'constructors and destructors'),
    (De: 'der Rumpf gehört zu einer anderen Routine'; En: 'the body belongs to another routine'),
    (De: 'kein Rumpf'; En: 'no body'),
    (De: 'verschachtelte Routinen oder lokale Typen'; En: 'nested routines or local types'),
    (De: 'der Empfänger ist kein einfacher Name'; En: 'the receiver is not a simple name'),
    (De: 'Methode ohne Empfänger'; En: 'method without receiver'),
    (De: 'der Aufruf steht in einem with-Rumpf'; En: 'the call is in a with body'),
    (De: 'der Aufruf steht in einer anonymen Methode'; En: 'the call is in an anonymous method'),
    (De: 'an dieser Stelle nicht einbettbar'; En: 'cannot be inlined at this position'),
    (De: 'die Reihenfolge der Aufrufe änderte sich'; En: 'the order of the calls would change'),
    (De: 'Result wird in einer Schleife gesetzt'; En: 'Result is set in a loop'),
    (De: 'Syntaxfehler in der Methode'; En: 'syntax error in the method'),
    (De: 'Result wird vor dem Setzen gelesen'; En: 'Result is read before it is set'),
    (De: ' unbekannt'; En: ' unknown'),
    (De: ' ist am Aufruf nicht sichtbar'; En: ' is not visible at the call'),
    (De: 'der Ergebnistyp bedeutet am Aufruf etwas anderes';
     En: 'the result type means something different at the call'),
    (De: 'der Vorgabewert von %s bedeutet am Aufruf etwas anderes';
     En: 'the default value of %s means something different at the call'),
    (De: 'das Argument für %s ist keine einfache Variable'; En: 'the argument for %s is not a simple variable'),
    (De: 'der Typ von %s bedeutet am Aufruf etwas anderes';
     En: 'the type of %s means something different at the call'),
    (De: 'Methode %s einbetten'; En: 'Inline method %s'),
    (De: 'Routine %s einbetten'; En: 'Inline routine %s'),
    (De: 'generische Methode'; En: 'generic method'),
    (De: 'anonyme Methode im Rumpf'; En: 'anonymous method in the body'),
    (De: 'Prozedur im Ausdruck'; En: 'procedure in the expression'),
    (De: 'zu viele Argumente'; En: 'too many arguments'),
    (De: 'zu wenige Argumente'; En: 'too few arguments'),
    (De: 'Exit mitten im Rumpf'; En: 'Exit in the middle of the body'),
    (De: ' bedeutet am Aufruf etwas anderes'; En: ' means something different at the call'),
    (De: 'ein Typ bedeutet am Aufruf etwas anderes'; En: 'a type means something different at the call'),
    (De: 'rekursiv'; En: 'recursive'),
    (De: 'Marken'; En: 'labels'),
    (De: 'mehrere Exit'; En: 'several Exit'),
    (De: 'untypisierter Parameter '; En: 'untyped parameter '));

{$SCOPEDENUMS OFF}

type
  TLocal = TRoutineLocal;
  TLocalKind = TRoutineLocalKind;

{$SCOPEDENUMS ON}
  TExitMode = (NoExit, LastExit, GuardExit);
{$SCOPEDENUMS OFF}

  /// <summary>Ersetzung im Text der Methode: Offsets Start..Finish (exklusiv) werden zu Text.</summary>
  TReplacement = record
    Start: Integer;
    Finish: Integer;
    Text: string;
  end;

  TParameterInfo = record
    Name: string;
    Modifier: TParameterModifier;
    TypeText: string;
    TypeNode: TSyntaxNode;
    DefaultValue: TSyntaxNode;
  end;

  /// <summary>Quellen von „Methode einbetten“: Aufrufer, Methode, Aufruf und die daraus gelesenen Teile.
  /// </summary>
  TMethodInlinerSources = class
  public
    Caller: TInlineSource;
    Callee: TInlineSource;
    Routine: TSyntaxNode;
    Options: TInlineOptions;
    Call: TInlineCall;
    CalleeTokens: TArray<TPascalToken>;
    CallerTokens: TArray<TPascalToken>;
    ShortName: string;
    CalleeClass: string;
    CallerClass: string;
    ReceiverText: string;
    ResultName: string;
    ResultType: string;
    LineBreak: string;
    IndentUnit: string;
    Header: TSyntaxNode;
    ReturnType: TSyntaxNode;
    CalleeBody: TSyntaxNode;
    CallerRoutine: TSyntaxNode;
    CallerBody: TSyntaxNode;
    Host: TSyntaxNode;
    IsFunction: Boolean;
    IsMethod: Boolean;
    /// <summary>Kann der Rumpf Speicher außerhalb seiner lokalen Namen ändern?</summary>
    Mutates: Boolean;
    Locals: TArray<TLocal>;
    CallerLocals: TArray<TLocal>;
    CalleeFlow: TFlowSignatureLookup;
    Parameters: TArray<TParameterInfo>;
  end;

  /// <summary>Arbeitsstand von „Methode einbetten“: neue Namen, Ersetzungen und der erzeugte Text.</summary>
  TMethodInlinerState = class(TMethodInlinerSources)
  public
    NewNames: TArray<string>;
    ParameterText: TArray<string>;
    /// <summary>Erste Namen der Argumente für var- und out-Parameter.</summary>
    ArgumentNames: TArray<string>;
    Statements: TArray<TSyntaxNode>;
    ExitMode: TExitMode;
    ExitStatement: TSyntaxNode;
    ExitValue: TSyntaxNode;
    Guard: TSyntaxNode;
    GuardIndex: Integer;
    SimpleExpression: TSyntaxNode;
    Replacements: TList<TReplacement>;
    Taken: TDictionary<string, Boolean>;
    Lines: TArray<string>;
    VarEntries: TArray<string>;
    ConstEntries: TArray<string>;
    Edits: TArray<TTextEdit>;
    /// <summary>Arbeitsstand für den Aufruf in ACaller und die Methode ACallee; Syntaxbäume gehören dem
    /// Aufrufer.</summary>
    constructor Create(const ACaller: TInlineSource; const ACallee: TInlineCallee;
      const AOptions: TInlineOptions);
    destructor Destroy; override;
    { Text }
    /// <summary>Merkt eine Ersetzung von AStart bis AFinish im Methodentext durch AText vor.</summary>
    procedure Replace(AStart, AFinish: Integer; const AText: string);
    function Unique(const ABase: string): string;
    /// <summary>Text der Anweisung AStatement mit den Ersetzungen, neu eingerückt.</summary>
    function Normalized(AStatement: TSyntaxNode): string;
    /// <summary>Text von ANode mit den Ersetzungen und dem Zeilenumbruch der Unit.</summary>
    function RenderNode(ANode: TSyntaxNode): string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.RoutineBody;

{ Freie Hilfen }

/// <summary>Text AStart..AFinish von AText mit den (sortierten) Ersetzungen darin.</summary>
function Render(const AText: string; AReplacements: TList<TReplacement>; AStart, AFinish: Integer): string;
var
  mPosition: Integer;
  mReplacement: TReplacement;
begin
  Result := '';
  mPosition := AStart;
  for mReplacement in AReplacements do
  begin
    if (mReplacement.Start >= mPosition) and (mReplacement.Finish <= AFinish) then
    begin
      Result := Result + Copy(AText, mPosition + 1, mReplacement.Start - mPosition) + mReplacement.Text;
      mPosition := mReplacement.Finish;
    end;
  end;
  Result := Result + Copy(AText, mPosition + 1, AFinish - mPosition);
end;

{ TMethodInlinerState: Rahmen }

constructor TMethodInlinerState.Create(const ACaller: TInlineSource; const ACallee: TInlineCallee;
  const AOptions: TInlineOptions);
begin
  inherited Create;
  Caller := ACaller;
  Callee := ACallee.Source;
  Routine := ACallee.Routine;
  Options := AOptions;
  GuardIndex := -1;
  Replacements := TList<TReplacement>.Create;
  Taken := TDictionary<string, Boolean>.Create;
end;

destructor TMethodInlinerState.Destroy;
begin
  FreeAndNil(Taken);
  FreeAndNil(Replacements);
  inherited;
end;

{ TMethodInlinerState: Text }

procedure TMethodInlinerState.Replace(AStart, AFinish: Integer; const AText: string);
var
  mItem: TReplacement;
begin
  mItem.Start := AStart;
  mItem.Finish := AFinish;
  mItem.Text := AText;
  Replacements.Add(mItem);
end;

/// <summary>ABase bzw. ABase2, ABase3 …: der erste freie Name; danach vergeben.</summary>
function TMethodInlinerState.Unique(const ABase: string): string;
var
  mNumber: Integer;
begin
  Result := ABase;
  mNumber := 2;
  while Taken.ContainsKey(LowerCase(Result)) do
  begin
    Result := ABase + IntToStr(mNumber);
    Inc(mNumber);
  end;
  Taken.AddOrSetValue(LowerCase(Result), True);
end;

function TMethodInlinerState.Normalized(AStatement: TSyntaxNode): string;
begin
  Result := TRoutineBody.Reindent(Render(Callee.Text, Replacements, AStatement.StartOffset, AStatement.EndOffset),
    TTextLines.IndentOf(Callee.Text, AStatement.StartPos.Line), '', LineBreak);
end;

function TMethodInlinerState.RenderNode(ANode: TSyntaxNode): string;
begin
  Result := TTextLines.NormalizeLineBreaks(Render(Callee.Text, Replacements, ANode.StartOffset, ANode.EndOffset),
    LineBreak);
end;


initialization
  TAtlasTextTables.Add('Editing.Internals.Inlining.Method', cTexts);

end.