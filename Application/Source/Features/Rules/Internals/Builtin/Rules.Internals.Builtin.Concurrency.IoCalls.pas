/// <summary>Aufrufe, die den Hauptthread nur in bestimmten Lagen blockieren, etwa Dateizugriffe in Schleifen.</summary>
/// <remarks>
/// Aufrufe, die den Hauptthread nur in bestimmten Lagen blockieren (#3635, Liste ioCalls von
/// blocking-call-in-main-thread): Datei- und Verzeichnisaufrufe (TFile.*, TDirectory.GetFiles,
/// TStringList.LoadFromFile) in einer Schleife, synchrone HTTP-Aufrufe (TNetHTTPClient.Get, THTTPClient.Post,
/// TIdHTTP.Get) überall. Ein Eintrag heißt Typ.Methode oder Typ.* (jede Methode); enthält der Typname HTTP, gilt er
/// als Netzaufruf, sonst als Dateiaufruf. Prozess starten und warten melden schon die Wait-Aufrufe der Liste calls
/// (WaitForSingleObject nach CreateProcess).
///
/// Der Empfänger ist der Typname selbst (TFile.ReadAllText, auch mit Unit davor) oder ein Ausdruck, dessen Typ die
/// Namensauflösung sicher kennt (FListe.LoadFromFile mit FListe: TStringList); Letzteres nur für Einträge mit
/// Methodennamen, nicht für Typ.*. Die Namensauflösung wird erst bei einem solchen Ausdruck angelegt.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.IoCalls;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.ExpressionTypes,
  Rules.Contract,
  Rules.Internals.TypedScope;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines blockierenden Aufrufs aus ioCalls: Datei (nur in einer Schleife) oder Netz (überall).</summary>
  TIoCallKind = (None, FileSystem, Network);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Eintrag von ioCalls.</summary>
  TIoCallPattern = record
    TypeName: string;
    /// <summary>Methodenname; '*' = jede Methode.</summary>
    Member: string;
    Network: Boolean;
  end;

  TBlockingIoCalls = class
  private
    FContext: TRuleContext;
    FPatterns: TArray<TIoCallPattern>;
    FScope: TTypedScope;
    FTypes: TExpressionTypes;
    /// <summary>Typname des Ausdrucks ANode ohne Unit und Typargumente; '' bei unbekanntem Typ.</summary>
    function TypeNameOf(ANode: TSyntaxNode): string;
    /// <summary>Passt der Eintrag APattern zum Aufrufziel ACallee (Typ.Methode)?</summary>
    function Match(const APattern: TIoCallPattern; ACallee: TSyntaxNode): Boolean;
    /// <summary>Art des Aufrufs zum Eintrag APattern: Netz oder Dateisystem.</summary>
    function KindOf(const APattern: TIoCallPattern): TIoCallKind;
  public
    /// <summary>AEntries: die Liste ioCalls der Regel; AContext.Tree muss gesetzt sein.</summary>
    constructor Create(const AContext: TRuleContext; const AEntries: TArray<string>);
    destructor Destroy; override;
    /// <summary>Die Vorgabe von ioCalls.</summary>
    class function DefaultEntries: TArray<string>; static;
    /// <summary>Einträge als Muster; Einträge ohne Punkt zählen nicht.</summary>
    class function Parse(const AEntries: TArray<string>): TArray<TIoCallPattern>; static;
    /// <summary>Steht in der Liste ein Eintrag?</summary>
    function Active: Boolean;
    /// <summary>Art des Aufrufs mit dem Aufrufziel ACallee (MemberAccess); None, wenn er in keinem Eintrag steht
    /// oder der Typ des Empfängers nicht sicher bekannt ist. Dateiaufrufe zählen nur mit AInLoop (siehe InLoopBody).
    /// </summary>
    function Classify(ACallee: TSyntaxNode; AInLoop: Boolean): TIoCallKind;
    /// <summary>Steht ANode im wiederholten Teil einer Schleife seiner Routine (Rumpf von for und for-in,
    /// Bedingung und Rumpf von while und repeat)? Die Liste, über die for-in läuft, wird nur einmal ausgewertet.
    /// </summary>
    class function InLoopBody(ANode: TSyntaxNode): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Semantics.ExpressionTypes.Contract,
  Rules.Internals.Trees;

const
  cHttpMethods: array[0..6] of string = ('Get', 'Post', 'Put', 'Delete', 'Head', 'Patch', 'Execute');

{ TBlockingIoCalls }

constructor TBlockingIoCalls.Create(const AContext: TRuleContext; const AEntries: TArray<string>);
begin
  inherited Create;
  FContext := AContext;
  FPatterns := Parse(AEntries);
end;

destructor TBlockingIoCalls.Destroy;
begin
  FTypes.Free;
  FScope.Free;
  inherited;
end;

class function TBlockingIoCalls.DefaultEntries: TArray<string>;
var
  mMethod: string;
begin
  Result := TArray<string>.Create('TFile.*', 'TDirectory.GetFiles', 'TDirectory.GetDirectories',
    'TDirectory.GetFileSystemEntries', 'TStringList.LoadFromFile');
  for mMethod in cHttpMethods do
  begin
    Result := Result + ['TNetHTTPClient.' + mMethod, 'THTTPClient.' + mMethod];
  end;
  Result := Result + ['TIdHTTP.Get', 'TIdHTTP.Post'];
end;

class function TBlockingIoCalls.Parse(const AEntries: TArray<string>): TArray<TIoCallPattern>;
var
  mEntry: string;
  mDot: Integer;
  mPattern: TIoCallPattern;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    mDot := LastDelimiter('.', mEntry);
    if (mDot > 1) and (mDot < Length(mEntry)) then
    begin
      mPattern.TypeName := Trim(Copy(mEntry, 1, mDot - 1));
      mPattern.Member := Trim(Copy(mEntry, mDot + 1, MaxInt));
      mPattern.Network := ContainsText(mPattern.TypeName, 'HTTP');
      Result := Result + [mPattern];
    end;
  end;
end;

function TBlockingIoCalls.Active: Boolean;
begin
  Result := FPatterns <> nil;
end;

// Typname des Ausdrucks ANode ohne Unit und Typargumente; '' bei unbekanntem Typ.
function TBlockingIoCalls.TypeNameOf(ANode: TSyntaxNode): string;
var
  mOptions: TExpressionTypeOptions;
  mInfo: TExpressionTypeInfo;
begin
  if FTypes = nil then
  begin
    FScope := TTypedScope.Create(FContext);
    mOptions := TExpressionTypeOptions.Default;
    mOptions.Conversions := False;
    mOptions.ConstValue := False;
    FTypes := TExpressionTypes.Create(FScope.Resolver, FContext.Tree, FScope.FileName, FContext.Text, FContext.Index,
      mOptions);
  end;
  mInfo := FTypes.Describe(ANode);
  Result := '';
  if mInfo.Found then
  begin
    Result := mInfo.TypeName;
    Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
  end;
end;

// Passt der Eintrag zum Aufrufziel ACallee (Typ.Methode)? Der Typ ist der Typname im Aufruf oder der sicher bekannte
// Typ des Empfängers.
function TBlockingIoCalls.Match(const APattern: TIoCallPattern; ACallee: TSyntaxNode): Boolean;
var
  mReceiver: TSyntaxNode;
begin
  Result := False;
  if (APattern.Member <> '*') and not SameText(APattern.Member, ACallee.Name) then
  begin
    Exit;
  end;
  mReceiver := ACallee[0];
  // Der Typname selbst: TFile.ReadAllText bzw. System.IOUtils.TFile.ReadAllText.
  if (mReceiver.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    SameText(mReceiver.Name, APattern.TypeName) then
  begin
    Exit(True);
  end;
  // Typ.* gilt nur für den Typnamen selbst (TFile.…): Für Variablen müsste jeder Aufruf jeder Datei typisiert werden.
  if APattern.Member = '*' then
  begin
    Exit(False);
  end;
  Result := SameText(TypeNameOf(mReceiver), APattern.TypeName);
end;

function TBlockingIoCalls.KindOf(const APattern: TIoCallPattern): TIoCallKind;
begin
  Result := TIoCallKind.FileSystem;
  if APattern.Network then
  begin
    Result := TIoCallKind.Network;
  end;
end;

function TBlockingIoCalls.Classify(ACallee: TSyntaxNode; AInLoop: Boolean): TIoCallKind;
var
  mPattern: TIoCallPattern;
begin
  Result := TIoCallKind.None;
  if (ACallee.Kind <> TSyntaxKind.MemberAccess) or (ACallee.ChildCount = 0) then
  begin
    Exit;
  end;
  for mPattern in FPatterns do
  begin
    if (mPattern.Network or AInLoop) and Match(mPattern, ACallee) then
    begin
      Exit(KindOf(mPattern));
    end;
  end;
end;

class function TBlockingIoCalls.InLoopBody(ANode: TSyntaxNode): Boolean;
var
  mChild, mParent: TSyntaxNode;
begin
  Result := False;
  mChild := ANode;
  mParent := ANode.Parent;
  while (mParent <> nil) and not (mParent.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]) do
  begin
    if mParent.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement] then
    begin
      Exit(True);
    end;
    if (mParent.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement]) and
      (mParent[mParent.ChildCount - 1] = mChild) then
    begin
      Exit(True);
    end;
    mChild := mParent;
    mParent := mParent.Parent;
  end;
end;

end.
