/// <summary>Bewertet, ob ein Rumpf eine Ausnahme nach außen lassen kann; gemeinsam für ota-entry-without-guard
/// und windows-hook-unsafe.</summary>
/// <remarks>
/// Ein Rumpf kann werfen, wenn er außerhalb eines try … except, das alle Ausnahmen fängt, und außerhalb einer
/// Schutzroutine aus "guards" etwas aufruft, raise enthält oder mit as umwandelt. Nicht als Wurf zählen eingebaute
/// und reine RTL-Routinen, zusätzlich übergebene sichere Aufrufe, Typumwandlungen, inherited, anonyme Methoden
/// (laufen später) und Aufrufe von Routinen der Unit, deren Rumpf selbst nicht werfen kann (bis vier Ebenen tief).
/// Rümpfe, die nur Werte zuweisen (Felder, Result), zählen nur mit raise und as; das gilt kleinen Notifier-Gettern.
/// Bei Hook- und Fensterprozeduren (ForHooks) ist Result := X.Verarbeite(…) dagegen der ganze Rumpf: Dort zählen
/// Aufrufe immer, und die Bewertung folgt X.M in die Methode der Unit, wenn der Typ von X dort steht.
/// Die Korrekturen legen den Rumpf in die erste Schutzroutine bzw. in try … except mit Meldung über ein
/// ILogger-Feld.
/// </remarks>
unit Rules.Internals.Builtin.OpenTools.ThrowRisk;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry,
  Rules.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Was im Rumpf werfen kann.</summary>
  TThrowRisk = (None, Call, Raising, AsCast);
  {$SCOPEDENUMS OFF}

  /// <summary>Bewertung "kann werfen" für die Routinen einer Unit; je Regellauf eine Instanz.</summary>
  TThrowRiskScan = class
  private
    FContext: TRuleContext;
    FRoutines: TArray<TSyntaxNode>;
    /// <summary>Vorfahren und Typen der Unit; gehört dem Aufrufer.</summary>
    FAncestry: TAncestry;
    FGuards, FSafeCalls: TArray<string>;
    /// <summary>cSafeRoutines als dynamisches Array.</summary>
    FBuiltins: TArray<string>;
    /// <summary>Routinen der Unit, deren Rumpf werfen kann (True) bzw. nicht (False); nur endgültige Ergebnisse.
    /// </summary>
    FThrows: TDictionary<TSyntaxNode, Boolean>;
    /// <summary>Routinen in Arbeit mit ihrer Stelle in der Aufrufkette (0 = außen); sie gelten vorläufig als sicher.
    /// </summary>
    FOpen: TDictionary<TSyntaxNode, Integer>;
    /// <summary>Äußerste Routine in Arbeit, deren vorläufiges Ergebnis seit dem Beginn der laufenden Routine benutzt
    /// wurde; MaxInt ohne.</summary>
    FOutermostUsed: Integer;
    /// <summary>Galt seit dem Beginn der laufenden Routine eine als werfend, nur weil die Suche nicht tiefer geht?
    /// </summary>
    FDepthReached: Boolean;
    FRisk: TThrowRisk;
    FRiskText: string;
    /// <summary>Aufrufe übergehen (Rumpf nur aus Zuweisungen: nur raise und as zählen).</summary>
    FIgnoreCalls: Boolean;
    FForHooks: Boolean;
    /// <summary>Quelltext des Aufrufziels ohne Leerzeichen, zum Vergleich mit den Schutzroutinen.</summary>
    function TargetText(ATarget: TSyntaxNode): string;
    /// <summary>Ist ATarget eine Schutzroutine aus guards?</summary>
    function IsGuardCall(ATarget: TSyntaxNode): Boolean;
    /// <summary>T(x): Typumwandlung mit einem eingebauten, bekannten oder nach Konvention benannten Typ?</summary>
    function IsCast(ATarget: TSyntaxNode): Boolean;
    /// <summary>Ist ATarget eine der Routinen ANames: der bloße Name oder mit einer der Units AUnits davor, nicht eine
    /// eigene Routine oder Methode gleichen Namens?</summary>
    function IsSafeCall(ACaller, ATarget: TSyntaxNode; const ANames: TArray<string>;
      const AUnits: array of string): Boolean;
    /// <summary>Typ von X in X.M: X selbst, wenn es ein Typ ist, sonst der Typ der Variablen, des Felds oder der
    /// Eigenschaft X dieser Unit; '' unbekannt oder mehrdeutig.</summary>
    function ReceiverType(ATarget: TSyntaxNode): string;
    /// <summary>Routine der Unit hinter dem Aufrufziel (M, Self.M; mit ForHooks auch X.M); nil ohne.</summary>
    function UnitRoutine(ACaller: TSyntaxNode; ATarget: TSyntaxNode): TSyntaxNode;
    /// <summary>Kann die aufgerufene Routine werfen? Unbekannte Ziele und zu tiefe Ketten: ja.</summary>
    function CalleeThrows(ACaller, ATarget: TSyntaxNode; ADepth: Integer): Boolean;
    /// <summary>Wirft der Aufruf von ATarget sicher nicht?</summary>
    function SafeTarget(ACaller, ATarget: TSyntaxNode; ADepth: Integer): Boolean;
    /// <summary>Löst der except-Teil AExcept selbst wieder aus?</summary>
    class function HandlerRaises(AExcept: TSyntaxNode): Boolean; static;
    /// <summary>Schritt der Suche an einem try.</summary>
    function TryStep(ATry: TSyntaxNode; var ARisk: TThrowRisk): TSyntaxSearchStep;
    /// <summary>Schritt der Suche an einem Aufruf.</summary>
    function CallStep(ACaller, ACall: TSyntaxNode; ADepth: Integer; var ARisk: TThrowRisk;
      var AText: string): TSyntaxSearchStep;
    /// <summary>Erster Knoten unter ANode, der werfen kann; nil ohne.</summary>
    function FindRisk(ACaller, ANode: TSyntaxNode; ADepth: Integer): TSyntaxNode;
    /// <summary>Rumpf nur aus Zuweisungen und Risiko ein Aufruf?</summary>
    function OnlyAssigns(ABody: TSyntaxNode): Boolean;
    /// <summary>Name eines Felds vom Typ ILogger der Klasse; '' ohne.</summary>
    function LoggerField(const AClass: string): string;
    /// <summary>Lässt sich der Rumpf in eine anonyme Methode legen?</summary>
    function CanWrap(ARoutine: TSyntaxNode): Boolean;
    /// <summary>Korrektur: Rumpf als anonyme Methode an die erste Schutzroutine übergeben.</summary>
    function GuardFix(ARoutine, ABody: TSyntaxNode): TArray<TRuleFix>;
  public
    /// <summary>ARoutines sind die Routinen der Unit (TRuleDerived.Routines), AAncestry gehört dem Aufrufer;
    /// AGuards sind Schutzroutinen (Option guards), ASafeCalls Routinen der Unit Windows, die nicht werfen.</summary>
    constructor Create(const AContext: TRuleContext; const ARoutines: TArray<TSyntaxNode>; AAncestry: TAncestry;
      const AGuards, ASafeCalls: TArray<string>);
    /// <summary>Gibt die Zwischenergebnisse frei.</summary>
    destructor Destroy; override;
    /// <summary>Erster Knoten im Rumpf von ARoutine, über den eine Ausnahme nach außen gelangt; nil ohne. Setzt
    /// Risk und RiskText.</summary>
    function Escaping(ARoutine: TSyntaxNode): TSyntaxNode;
    /// <summary>Korrekturen für ARoutine: Rumpf über die erste Schutzroutine laufen lassen bzw. in try … except mit
    /// Meldung über ein ILogger-Feld der Klasse legen.</summary>
    function Fixes(ARoutine: TSyntaxNode): TArray<TRuleFix>;
    /// <summary>Methode der Unit hinter X.M, wenn der Typ von X in der Unit steht (auch ein Vorfahr mit dem Rumpf);
    /// nil ohne.</summary>
    function ReceiverMethod(ATarget: TSyntaxNode): TSyntaxNode;
    /// <summary>Strenger für Hook- und Fensterprozeduren: Aufrufe zählen auch in Rümpfen nur aus Zuweisungen, und
    /// X.M wird in die Methode der Unit verfolgt.</summary>
    property ForHooks: Boolean read FForHooks write FForHooks;
    /// <summary>Art des zuletzt mit Escaping gefundenen Risikos.</summary>
    property Risk: TThrowRisk read FRisk;
    /// <summary>Aufrufziel des zuletzt gefundenen Risikos (bei TThrowRisk.Call) wie im Quelltext, in einer Zeile.
    /// </summary>
    property RiskText: string read FRiskText;
  end;

/// <summary>Text vor einer Klammer, ohne Leerraum: TAtlasGuard.Run(TAtlasFeature.Menu, → TAtlasGuard.Run.</summary>
function GuardName(const AGuard: string): string;
/// <summary>Steht ARoutine auf oberster Ebene: in der implementation einer Unit bzw. direkt in einem Programm oder einer
/// Bibliothek (dort gibt es keinen solchen Abschnitt)?</summary>
function IsUnitRoutine(ARoutine: TSyntaxNode): Boolean;
/// <summary>Passt das Aufrufziel ATarget (Quelltext ohne Leerraum, z. B. TTask.Run oder mForm.ShowModal) zum
/// Muster APattern? Mit Punkt gilt das ganze Ziel, sonst nur der letzte Namensteil; * und ? als Platzhalter.
/// </summary>
function MatchesCallPattern(const ATarget, APattern: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Builtin.Concurrency.ThreadExecute,
  Rules.Internals.Builtin.Flow.Shared,
  Rules.Internals.Builtin.Unused.Shared,
  System.Math;

{$SCOPEDENUMS ON}

type
  /// <summary>Titel der Korrekturen in beiden Sprachen.</summary>
  TThrowRiskText = (WrapGuard, WrapTry);

const
  cTexts: array[TThrowRiskText] of TAtlasText = (
    (De: 'Rumpf über %s laufen lassen'; En: 'Run the body through %s'),
    (De: 'Rumpf in try … except mit Meldung über %s einschließen';
     En: 'Wrap the body in try … except with a message via %s'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Eingebaute und reine RTL-Routinen, die nicht werfen (Typen, Zeichenketten, Mengen).</summary>
  cSafeRoutines: array[0..39] of string = ('Exit', 'Break', 'Continue', 'Assigned', 'Length', 'High', 'Low',
    'SizeOf', 'Ord', 'Chr', 'Inc', 'Dec', 'Include', 'Exclude', 'Succ', 'Pred', 'Odd', 'Abs', 'Default', 'Supports',
    'Min', 'Max', 'SameText', 'SameStr', 'CompareText', 'CompareStr', 'Pos', 'Copy', 'LowerCase', 'UpperCase',
    'Trim', 'TrimLeft', 'TrimRight', 'IntToStr', 'BoolToStr', 'StartsText', 'EndsText', 'ContainsText',
    'ExtractFileName', 'ExtractFileExt');
  /// <summary>Einfache Typen für Umwandlungen T(x), auch die Ganzzahl- und Handle-Typen der Windows-API: Ohne deren
  /// Quelltext kennt der Index sie nicht.</summary>
  cCastTypes: array[0..45] of string = ('string', 'Pointer', 'TObject', 'NativeInt', 'NativeUInt', 'Integer',
    'Cardinal', 'Boolean', 'Byte', 'Word', 'ShortInt', 'SmallInt', 'LongInt', 'LongWord', 'Int64', 'UInt64', 'Char',
    'AnsiChar', 'WideChar', 'LongBool', 'DWORD', 'DWORD_PTR', 'UINT', 'UINT_PTR', 'INT_PTR', 'LONG_PTR', 'ULONG',
    'ULONG_PTR', 'BOOL', 'WPARAM', 'LPARAM', 'LRESULT', 'HRESULT', 'HWND', 'HDC', 'HHOOK', 'HMENU', 'HICON', 'HCURSOR',
    'HBITMAP', 'HBRUSH', 'HFONT', 'HRGN', 'HMODULE', 'HINST', 'COLORREF');
  /// <summary>Unitnamen, mit denen eine Routine der Windows-API qualifiziert sein kann.</summary>
  cWindowsUnits: array[0..1] of string = ('Windows', 'Winapi.Windows');
  /// <summary>Units der Routinen aus cSafeRoutines, mit und ohne Namespace.</summary>
  cSafeUnits: array[0..6] of string = ('System', 'SysUtils', 'System.SysUtils', 'StrUtils', 'System.StrUtils', 'Math',
    'System.Math');
  /// <summary>Wie tief die Bewertung Aufrufen von Routinen der Unit folgt.</summary>
  cMaxDepth = 4;
  /// <summary>So viele Vorfahren sieht die Suche nach dem Rumpf einer Methode höchstens an (Kreise bei falschem
  /// Code).</summary>
  cMaxAncestors = 16;

function MatchesCallPattern(const ATarget, APattern: string): Boolean;
begin
  if Pos('.', APattern) > 0 then
  begin
    Result := MatchesWildcard(ATarget, APattern);
  end
  else
  begin
    Result := MatchesWildcard(Copy(ATarget, LastDelimiter('.', ATarget) + 1, MaxInt), APattern);
  end;
end;

function GuardName(const AGuard: string): string;
begin
  Result := AGuard;
  if Pos('(', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('(', Result) - 1);
  end;
  Result := StringReplace(Result, ' ', '', [rfReplaceAll]);
end;

function IsUnitRoutine(ARoutine: TSyntaxNode): Boolean;
begin
  Result := (ARoutine.Parent <> nil) and (ARoutine.Parent.Kind in [TSyntaxKind.ImplementationSection,
    TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile]);
end;

// Name nach der Typkonvention (TMenuItem, IOTAModule, Zeigertypen wie PCWPStruct): Ohne Quelltext der VCL kennt
// der Index den Typ nicht.
function TypeLikeName(const AName: string): Boolean;
begin
  Result := (Length(AName) > 2) and CharInSet(AName[1], ['T', 'I', 'P']) and CharInSet(AName[2], ['A'..'Z']) and
    (Pos('.', AName) = 0);
end;

{ TThrowRiskScan }

constructor TThrowRiskScan.Create(const AContext: TRuleContext; const ARoutines: TArray<TSyntaxNode>;
  AAncestry: TAncestry; const AGuards, ASafeCalls: TArray<string>);
var
  mIndex: Integer;
begin
  inherited Create;
  FContext := AContext;
  FRoutines := ARoutines;
  FAncestry := AAncestry;
  FGuards := AGuards;
  FSafeCalls := ASafeCalls;
  SetLength(FBuiltins, Length(cSafeRoutines));
  for mIndex := 0 to High(cSafeRoutines) do
  begin
    FBuiltins[mIndex] := cSafeRoutines[mIndex];
  end;
  FThrows := TDictionary<TSyntaxNode, Boolean>.Create;
  FOpen := TDictionary<TSyntaxNode, Integer>.Create;
  FOutermostUsed := MaxInt;
end;

destructor TThrowRiskScan.Destroy;
begin
  FOpen.Free;
  FThrows.Free;
  FRoutines := nil;
  FGuards := nil;
  FSafeCalls := nil;
  FBuiltins := nil;
  FRiskText := '';
  inherited;
end;

function TThrowRiskScan.TargetText(ATarget: TSyntaxNode): string;
begin
  Result := StringReplace(SourceText(FContext.Text, ATarget), ' ', '', [rfReplaceAll]);
end;

function TThrowRiskScan.IsGuardCall(ATarget: TSyntaxNode): Boolean;
var
  mText, mGuard: string;
begin
  mText := TargetText(ATarget);
  for mGuard in FGuards do
  begin
    if (GuardName(mGuard) <> '') and MatchesCallPattern(mText, GuardName(mGuard)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// T(x): Typumwandlung mit einem eingebauten Typ, einem Typ der Datei bzw. des Index oder einem Typnamen.
function TThrowRiskScan.IsCast(ATarget: TSyntaxNode): Boolean;
begin
  Result := (ATarget.Kind = TSyntaxKind.Identifier) and (ATarget.Parent <> nil) and
    (ATarget.Parent.ChildCount = 2) and (MatchText(ATarget.Name, cCastTypes) or TypeLikeName(ATarget.Name) or
    FAncestry.IsDeclaredType(ATarget.Name) or FAncestry.IsTypeAlias(ATarget.Name));
end;

function TThrowRiskScan.IsSafeCall(ACaller, ATarget: TSyntaxNode; const ANames: TArray<string>;
  const AUnits: array of string): Boolean;
begin
  Result := MatchText(ATarget.Name, ANames) and ((ATarget.Kind = TSyntaxKind.Identifier) or
    ((ATarget.ChildCount = 1) and MatchText(TSyntaxNodes.DottedName(ATarget[0]), AUnits))) and
    (UnitRoutine(ACaller, ATarget) = nil);
end;

function TThrowRiskScan.ReceiverType(ATarget: TSyntaxNode): string;
var
  mSymbol: TIndexSymbol;
  mName, mType: string;
begin
  Result := '';
  if (ATarget.Kind <> TSyntaxKind.MemberAccess) or (ATarget.ChildCount <> 1) or
    not (ATarget[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
  begin
    Exit;
  end;
  mName := ATarget[0].Name;
  if FAncestry.IsDeclaredType(mName) then
  begin
    Exit(mName);
  end;
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_]) and
      SameText(mSymbol.Name, mName) then
    begin
      mType := TTextNames.BareTypeName(mSymbol.TypeName);
      if (Result <> '') and not SameText(Result, mType) then
      begin
        // Zwei Klassen mit einem Feld gleichen Namens und verschiedenem Typ.
        Exit('');
      end;
      Result := mType;
    end;
  end;
end;

function TThrowRiskScan.ReceiverMethod(ATarget: TSyntaxNode): TSyntaxNode;
var
  mType: string;
  mDepth: Integer;
  mRoutine: TSyntaxNode;
begin
  mType := ReceiverType(ATarget);
  mDepth := 0;
  while (mType <> '') and (mDepth < cMaxAncestors) do
  begin
    for mRoutine in FRoutines do
    begin
      if IsUnitRoutine(mRoutine) and SameText(mRoutine.Name, mType + '.' + ATarget.Name) then
      begin
        Exit(mRoutine);
      end;
    end;
    mType := FAncestry.ParentOf(mType);
    Inc(mDepth);
  end;
  Result := nil;
end;

// Routine der Unit hinter dem Aufrufziel: freie Routine M oder Methode der Klasse des Aufrufers (M, Self.M).
function TThrowRiskScan.UnitRoutine(ACaller: TSyntaxNode; ATarget: TSyntaxNode): TSyntaxNode;
var
  mRoutine, mTop: TSyntaxNode;
  mClass: string;
begin
  Result := nil;
  if (ATarget.Kind = TSyntaxKind.MemberAccess) and ((ATarget.ChildCount = 0) or
    not ((ATarget[0].Kind = TSyntaxKind.Identifier) and SameText(ATarget[0].Name, 'Self'))) then
  begin
    if FForHooks then
    begin
      Result := ReceiverMethod(ATarget);
    end;
    Exit;
  end;
  mTop := ACaller;
  while (mTop.Parent <> nil) and not IsUnitRoutine(mTop) do
  begin
    mTop := mTop.Parent;
  end;
  mClass := ClassPart(mTop.Name);
  for mRoutine in FRoutines do
  begin
    if (IsUnitRoutine(mRoutine) or (mRoutine.Parent = ACaller)) and (SameText(mRoutine.Name, ATarget.Name) or
      ((mClass <> '') and SameText(mRoutine.Name, mClass + '.' + ATarget.Name))) then
    begin
      Exit(mRoutine);
    end;
  end;
end;

function TThrowRiskScan.CalleeThrows(ACaller, ATarget: TSyntaxNode; ADepth: Integer): Boolean;
var
  mCallee, mBody: TSyntaxNode;
  mPosition, mOuterUsed: Integer;
  mOuterDepth: Boolean;
begin
  mCallee := UnitRoutine(ACaller, ATarget);
  if mCallee = nil then
  begin
    Exit(True);
  end;
  if FThrows.TryGetValue(mCallee, Result) then
  begin
    Exit;
  end;
  if ADepth >= cMaxDepth then
  begin
    FDepthReached := True;
    Exit(True);
  end;
  // Rekursion: in Arbeit gilt als sicher, der Rumpf entscheidet.
  if FOpen.TryGetValue(mCallee, mPosition) then
  begin
    FOutermostUsed := Min(FOutermostUsed, mPosition);
    Exit(False);
  end;
  mOuterUsed := FOutermostUsed;
  FOutermostUsed := MaxInt;
  mOuterDepth := FDepthReached;
  FDepthReached := False;
  mPosition := FOpen.Count;
  FOpen.Add(mCallee, mPosition);
  mBody := mCallee.FindChild(TSyntaxKind.Block);
  Result := (mBody = nil) or (FindRisk(mCallee, mBody, ADepth + 1) <> nil);
  FOpen.Remove(mCallee);
  // "Sicher" ist erst endgültig, wenn es nicht am vorläufigen Ergebnis einer Routine weiter außen hängt, "werfend" erst,
  // wenn es nicht an der Tiefenbegrenzung liegt.
  if (Result and not FDepthReached) or (not Result and (FOutermostUsed >= mPosition)) then
  begin
    FThrows.Add(mCallee, Result);
    FOutermostUsed := MaxInt;
  end;
  FDepthReached := FDepthReached or mOuterDepth;
  FOutermostUsed := Min(FOutermostUsed, mOuterUsed);
end;

function TThrowRiskScan.SafeTarget(ACaller, ATarget: TSyntaxNode; ADepth: Integer): Boolean;
begin
  case ATarget.Kind of
    TSyntaxKind.InheritedExpr:
      Result := True;
    TSyntaxKind.Identifier, TSyntaxKind.MemberAccess:
      Result := IsSafeCall(ACaller, ATarget, FBuiltins, cSafeUnits) or
        IsSafeCall(ACaller, ATarget, FSafeCalls, cWindowsUnits) or IsCast(ATarget) or
        not CalleeThrows(ACaller, ATarget, ADepth);
  else
    Result := False;
  end;
end;

// Löst der except-Teil AExcept selbst wieder aus (raise, auch raise;)?
class function TThrowRiskScan.HandlerRaises(AExcept: TSyntaxNode): Boolean;
begin
  Result := AExcept.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if ANode.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl] then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if ANode.Kind = TSyntaxKind.RaiseStatement then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

// Schritt der Suche an einem try: Fängt es jede Ausnahme, ist sein Inhalt geschützt; nur ein raise im Handler
// erreicht die IDE.
function TThrowRiskScan.TryStep(ATry: TSyntaxNode; var ARisk: TThrowRisk): TSyntaxSearchStep;
var
  mExcept: TSyntaxNode;
begin
  Result := TSyntaxSearchStep.Descend;
  if not CatchesAll(ATry) then
  begin
    Exit;
  end;
  mExcept := ATry.FindChild(TSyntaxKind.ExceptBlock);
  if (mExcept <> nil) and HandlerRaises(mExcept) then
  begin
    ARisk := TThrowRisk.Raising;
    Result := TSyntaxSearchStep.Found;
  end
  else
  begin
    Result := TSyntaxSearchStep.Skip;
  end;
end;

// Schritt der Suche an einem Aufruf: Schutzroutinen übergehen, sichere Ziele weitersuchen, sonst gefunden.
function TThrowRiskScan.CallStep(ACaller, ACall: TSyntaxNode; ADepth: Integer; var ARisk: TThrowRisk;
  var AText: string): TSyntaxSearchStep;
begin
  Result := TSyntaxSearchStep.Descend;
  if (ACall.ChildCount = 0) or FIgnoreCalls or
    ((ACall.Kind = TSyntaxKind.CallStatement) and (ACall[0].Kind = TSyntaxKind.Call)) then
  begin
    // Bei CallStatement um einen Call ist der Aufruf selbst das Kind.
    Exit;
  end;
  if IsGuardCall(ACall[0]) then
  begin
    Result := TSyntaxSearchStep.Skip;
  end
  else if not SafeTarget(ACaller, ACall[0], ADepth) then
  begin
    ARisk := TThrowRisk.Call;
    AText := TTextLines.CollapseSpace(SourceText(FContext.Text, ACall[0]));
    Result := TSyntaxSearchStep.Found;
  end;
end;

// Erster Knoten unter ANode, der werfen kann; nil ohne. Setzt FRisk und FRiskText.
function TThrowRiskScan.FindRisk(ACaller, ANode: TSyntaxNode; ADepth: Integer): TSyntaxNode;
var
  mRisk: TThrowRisk;
  mText: string;
begin
  mRisk := TThrowRisk.None;
  mText := '';
  Result := ANode.Search(
    function(AItem: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      case AItem.Kind of
        TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl, TSyntaxKind.VarSection, TSyntaxKind.ConstSection,
        TSyntaxKind.TypeSection:
          if AItem <> ANode then
          begin
            Result := TSyntaxSearchStep.Skip;
          end;
        TSyntaxKind.RaiseStatement:
          begin
            mRisk := TThrowRisk.Raising;
            Result := TSyntaxSearchStep.Found;
          end;
        TSyntaxKind.BinaryExpr:
          if SameText(AItem.Name, 'as') then
          begin
            mRisk := TThrowRisk.AsCast;
            Result := TSyntaxSearchStep.Found;
          end;
        TSyntaxKind.TryStatement:
          Result := TryStep(AItem, mRisk);
        TSyntaxKind.Call, TSyntaxKind.CallStatement:
          Result := CallStep(ACaller, AItem, ADepth, mRisk, mText);
      end;
    end);
  if (Result <> nil) and (ADepth = 0) then
  begin
    FRisk := mRisk;
    FRiskText := mText;
  end;
end;

// Besteht der Rumpf nur aus Zuweisungen (Felder setzen, Wert zurückgeben) und ist das gefundene Risiko ein Aufruf?
// Dann zählen nur raise und as.
function TThrowRiskScan.OnlyAssigns(ABody: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    if not (ABody[mIndex].Kind in [TSyntaxKind.AssignStatement, TSyntaxKind.EmptyStatement]) then
    begin
      Exit(False);
    end;
  end;
  Result := FRisk = TThrowRisk.Call;
end;

function TThrowRiskScan.LoggerField(const AClass: string): string;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Field) and SameText(mSymbol.Container, ShortName(AClass)) and
      SameText(ShortName(mSymbol.TypeName), 'ILogger') then
    begin
      Exit(mSymbol.Name);
    end;
  end;
  Result := '';
end;

/// <summary>Verlässt ABody die Routine mit Exit(Wert)? Anonyme Methoden darin zählen nicht: Ihr Exit gilt für sie
/// selbst.</summary>
function ExitsWithValue(ABody: TSyntaxNode): Boolean;
begin
  Result := ABody.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if ANode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 1) and
        (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'Exit') then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

// Lässt sich der Rumpf in eine anonyme Methode legen? Nicht mit Result, var- und out-Parametern (nicht
// einfangbar) und inherited. Auch Exit(Wert) und der Funktionsname als Ergebnis setzten dort keinen Wert mehr.
function TThrowRiskScan.CanWrap(ARoutine: TSyntaxNode): Boolean;
var
  mBlocked: TArray<string>;
  mBody: TSyntaxNode;
begin
  mBlocked := ['Result', MethodPart(ARoutine.Name)];
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := ANode.Kind <> TSyntaxKind.Block;
      if (ANode.Kind = TSyntaxKind.Parameter) and (ANode.Modifier in [TParameterModifier.VarParam,
        TParameterModifier.OutParam]) then
      begin
        mBlocked := mBlocked + [ANode.Name];
      end;
    end);
  mBody := ARoutine.FindChild(TSyntaxKind.Block);
  Result := (mBody <> nil) and not ExitsWithValue(mBody) and (mBody.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.InheritedExpr) or ((ANode.Kind = TSyntaxKind.Identifier) and
        MatchText(ANode.Name, mBlocked)) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) = nil);
end;

// Korrektur: Rumpf als anonyme Methode an die erste Schutzroutine übergeben.
function TThrowRiskScan.GuardFix(ARoutine, ABody: TSyntaxNode): TArray<TRuleFix>;
var
  mLines: TArray<string>;
  mLineBreak, mIndent, mStep, mPrefix, mText: string;
  mLine: Integer;
begin
  Result := nil;
  if (Length(FGuards) = 0) or (GuardName(FGuards[0]) = '') or (ABody.EndPos.Line - ABody.StartPos.Line < 2) or
    not CanWrap(ARoutine) then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(FContext.Text, mLineBreak);
  if (Trim(mLines[ABody.StartPos.Line]) <> 'begin') or not MatchText(Trim(mLines[ABody.EndPos.Line]),
    ['end;', 'end']) then
  begin
    Exit;
  end;
  mPrefix := TrimRight(FGuards[0]);
  if Pos('(', mPrefix) = 0 then
  begin
    mPrefix := mPrefix + '(';
  end;
  mIndent := TTextLines.IndentOf(mLines[ABody.StartPos.Line]);
  mStep := TRoutineBody.IndentUnit(FContext.Formatting);
  mText := mIndent + mStep + mPrefix + mLineBreak + mIndent + mStep + mStep + 'procedure' + mLineBreak +
    mIndent + mStep + mStep + 'begin' + mLineBreak;
  for mLine := ABody.StartPos.Line + 1 to ABody.EndPos.Line - 1 do
  begin
    if Trim(mLines[mLine]) = '' then
    begin
      mText := mText + mLines[mLine] + mLineBreak;
    end
    else
    begin
      mText := mText + mStep + mStep + mLines[mLine] + mLineBreak;
    end;
  end;
  mText := mText + mIndent + mStep + mStep + 'end);' + mLineBreak;
  Result := [TRuleFix.Create(cTexts[TThrowRiskText.WrapGuard].Fmt([GuardName(FGuards[0])]),
    [TTextEdit.Create(TTextRange.Create(ABody.StartPos.Line + 1, 0, ABody.EndPos.Line, 0), mText)])];
end;

function TThrowRiskScan.Fixes(ARoutine: TSyntaxNode): TArray<TRuleFix>;
var
  mLogger: string;
  mEdits: TArray<TTextEdit>;
  mBody: TSyntaxNode;
begin
  mBody := ARoutine.FindChild(TSyntaxKind.Block);
  if mBody = nil then
  begin
    Exit(nil);
  end;
  Result := GuardFix(ARoutine, mBody);
  mLogger := LoggerField(ClassPart(ARoutine.Name));
  if TryExceptEdits(FContext, mBody, mLogger, MethodPart(ARoutine.Name), mEdits) then
  begin
    Result := Result + [TRuleFix.Create(cTexts[TThrowRiskText.WrapTry].Fmt([mLogger]), mEdits)];
  end;
end;

function TThrowRiskScan.Escaping(ARoutine: TSyntaxNode): TSyntaxNode;
var
  mBody: TSyntaxNode;
begin
  FRisk := TThrowRisk.None;
  FRiskText := '';
  mBody := ARoutine.FindChild(TSyntaxKind.Block);
  if mBody = nil then
  begin
    Exit(nil);
  end;
  Result := FindRisk(ARoutine, mBody, 0);
  if (Result <> nil) and not FForHooks and OnlyAssigns(mBody) then
  begin
    FIgnoreCalls := True;
    try
      Result := FindRisk(ARoutine, mBody, 0);
    finally
      FIgnoreCalls := False;
    end;
    if Result = nil then
    begin
      FRisk := TThrowRisk.None;
      FRiskText := '';
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.OpenTools.ThrowRisk', cTexts);

end.
