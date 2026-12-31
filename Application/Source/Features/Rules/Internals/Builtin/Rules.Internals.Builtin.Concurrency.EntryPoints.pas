/// <summary>Einstiegspunkte des Hauptthreads für blocking-call-in-main-thread.</summary>
/// <remarks>
/// Einstiegspunkte des Hauptthreads für blocking-call-in-main-thread (#3635, Option entryPoints): Routinen, die die
/// VCL oder die IDE im Hauptthread aufruft. Ab hier folgt die Regel den Aufrufen in andere Routinen.
///
/// - handlers: Methoden mit einem Parameter Sender (Ereignis-Handler).
/// - forms: Methoden von Formularen und Frames (TForm, TCustomForm, TFrame, TCustomFrame und Nachfahren).
/// - timers: Timer-Überschreibung in Nachfahren von TTimer und Methoden, die der Unit OnTimer zugewiesen werden.
/// - paint: Paint, CreateWnd und WndProc in Steuerelementen.
/// - notifiers: Methoden von Klassen, die ToolsAPI-Notifier (IOTA*Notifier, INTA*) umsetzen.
/// Methoden einer Thread-Klasse sind nie Einstiegspunkte und beenden jede Aufrufkette.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.EntryPoints;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Einstiegspunkts des Hauptthreads (Einträge von entryPoints).</summary>
  TMainThreadEntry = (Handlers, Forms, Timers, Paint, Notifiers);
{$SCOPEDENUMS OFF}
  TMainThreadEntries = set of TMainThreadEntry;

  /// <summary>Die Einstellung entryPoints einer Regel.</summary>
  TMainThreadEntryOptions = record
  public
    /// <summary>Alle Arten: die Vorgabe.</summary>
    class function All: TMainThreadEntries; static;
    /// <summary>Arten aus der Option entryPoints in AOptions (JSON-Text der Regel); unbekannte Namen zählen nicht.
    /// </summary>
    class function Parse(const AOptions: string): TMainThreadEntries; static;
    /// <summary>Name der Art wie in der Einstellung.</summary>
    class function NameOf(AKind: TMainThreadEntry): string; static;
  end;

  /// <summary>Entscheidet für die Routinen einer Datei, ob sie Einstiegspunkte des Hauptthreads sind. AAncestry
  /// und ATree gehören dem Aufrufer.</summary>
  TMainThreadEntryPoints = class
  private
    FAncestry: TAncestry;
    FThreads: TArray<string>;
    FKinds: TMainThreadEntries;
    // Namen der Methoden, die ein OnTimer der Datei bekommt; nil, bis die erste Anfrage kommt.
    FTimerHandlers: TArray<string>;
    FTimersRead: Boolean;
    FTree: TSyntaxTree;
    /// <summary>Setzt die Klasse AOwner oder einer ihrer Vorfahren einen Notifier der ToolsAPI um?</summary>
    function Notifier(const AOwner: string): Boolean;
    /// <summary>Ist AOwner ein Steuerelement, also eine bekannte Basisklasse oder ein Nachfahre davon?</summary>
    function Control(const AOwner: string): Boolean;
    /// <summary>Ist ARoutine ein Timer-Ereignis: Methode Timer einer TTimer-Ableitung oder einem OnTimer
    /// zugewiesen?</summary>
    function Timer(ARoutine: TSyntaxNode; const AOwner: string): Boolean;
    /// <summary>Namen der Methoden, die in der Datei einem OnTimer zugewiesen werden.</summary>
    procedure ReadTimerHandlers;
  public
    /// <summary>Einstiegspunkte der Arten AKinds über die Vorfahren AAncestry, die Thread-Klassen AThreads und den Baum
    /// ATree.</summary>
    constructor Create(AAncestry: TAncestry; const AThreads: TArray<string>; AKinds: TMainThreadEntries;
      ATree: TSyntaxTree);
    /// <summary>Ist ARoutine (RoutineDecl mit Rumpf) ein Einstiegspunkt der gewählten Arten?</summary>
    function IsEntry(ARoutine: TSyntaxNode): Boolean;
    /// <summary>Gehört ARoutine zu einer Thread-Klasse? Dann läuft sie nie im Hauptthread.</summary>
    function IsThreadMethod(ARoutine: TSyntaxNode): Boolean;
  end;

/// <summary>Methode mit einem Parameter Sender: OnClick, OnTimer und Verwandte.</summary>
function IsEventHandler(ARoutine: TSyntaxNode): Boolean;

/// <summary>Gehört die Klasse AOwner zu den Thread-Klassen AThreads oder erbt sie von TThread?</summary>
function IsThreadClass(AAncestry: TAncestry; const AThreads: TArray<string>; const AOwner: string): Boolean;

/// <summary>Erbt die Klasse AOwner von einem Formular oder Frame?</summary>
function IsFormClass(AAncestry: TAncestry; const AOwner: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.Concurrency.Syntax;

const
  cFormBaseClasses: array[0..3] of string = ('TCustomForm', 'TForm', 'TCustomFrame', 'TFrame');
  // Steuerelement-Basisklassen: Wer von einer erbt, malt über Paint und legt sein Fenster über CreateWnd an.
  cControlBaseClasses: array[0..7] of string = ('TControl', 'TWinControl', 'TGraphicControl', 'TCustomControl',
    'TCustomForm', 'TForm', 'TCustomFrame', 'TFrame');
  cPaintMethods: array[0..2] of string = ('Paint', 'CreateWnd', 'WndProc');
  cMaxAncestors = 32;

function IsEventHandler(ARoutine: TSyntaxNode): Boolean;
var
  mHeader, mParams: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  Result := False;
  if Pos('.', ARoutine.Name) = 0 then
  begin
    Exit;
  end;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader = nil then
  begin
    Exit;
  end;
  mParams := mHeader.FindChild(TSyntaxKind.Parameters);
  if mParams = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mParams.ChildCount - 1 do
  begin
    if mParams[mIndex].Kind = TSyntaxKind.Parameter then
    begin
      for mName in SplitString(mParams[mIndex].Name, ',') do
      begin
        if SameText(Trim(mName), 'Sender') then
        begin
          Exit(True);
        end;
      end;
    end;
  end;
end;

function IsThreadClass(AAncestry: TAncestry; const AThreads: TArray<string>; const AOwner: string): Boolean;
begin
  Result := MatchText(AOwner, AThreads) or AAncestry.DescendsFrom(AOwner, 'TThread');
end;

function IsFormClass(AAncestry: TAncestry; const AOwner: string): Boolean;
var
  mBase: string;
begin
  for mBase in cFormBaseClasses do
  begin
    if AAncestry.DescendsFrom(AOwner, mBase) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TMainThreadEntryOptions }

class function TMainThreadEntryOptions.All: TMainThreadEntries;
begin
  Result := [Low(TMainThreadEntry)..High(TMainThreadEntry)];
end;

class function TMainThreadEntryOptions.NameOf(AKind: TMainThreadEntry): string;
begin
  case AKind of
    TMainThreadEntry.Handlers:
      Result := 'handlers';
    TMainThreadEntry.Forms:
      Result := 'forms';
    TMainThreadEntry.Timers:
      Result := 'timers';
    TMainThreadEntry.Paint:
      Result := 'paint';
  else
    Result := 'notifiers';
  end;
end;

class function TMainThreadEntryOptions.Parse(const AOptions: string): TMainThreadEntries;
var
  mName: string;
  mKind: TMainThreadEntry;
begin
  Result := [];
  for mName in TRuleOptions.Strings(AOptions, 'entryPoints', nil) do
  begin
    for mKind := Low(TMainThreadEntry) to High(TMainThreadEntry) do
    begin
      if SameText(Trim(mName), NameOf(mKind)) then
      begin
        Include(Result, mKind);
      end;
    end;
  end;
  // Ohne Option oder mit leerer Liste gelten alle Arten; die Aufrufketten schaltet maxDepth ab.
  if (Result = []) and (Length(TRuleOptions.Strings(AOptions, 'entryPoints', nil)) = 0) then
  begin
    Result := All;
  end;
end;

{ TMainThreadEntryPoints }

constructor TMainThreadEntryPoints.Create(AAncestry: TAncestry; const AThreads: TArray<string>;
  AKinds: TMainThreadEntries; ATree: TSyntaxTree);
begin
  inherited Create;
  FAncestry := AAncestry;
  FThreads := AThreads;
  FKinds := AKinds;
  FTree := ATree;
end;

function TMainThreadEntryPoints.IsThreadMethod(ARoutine: TSyntaxNode): Boolean;
var
  mOwner: string;
begin
  mOwner := ClassPart(ARoutine.Name);
  Result := (mOwner <> '') and IsThreadClass(FAncestry, FThreads, mOwner);
end;

function TMainThreadEntryPoints.Control(const AOwner: string): Boolean;
var
  mBase: string;
begin
  for mBase in cControlBaseClasses do
  begin
    if SameText(AOwner, mBase) or FAncestry.DescendsFrom(AOwner, mBase) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Setzt die Klasse AOwner oder einer ihrer Vorfahren einen Notifier der ToolsAPI um?
function TMainThreadEntryPoints.Notifier(const AOwner: string): Boolean;
var
  mName, mAncestor: string;
  mClass: TSymbolLocation;
  mDepth: Integer;
begin
  mName := AOwner;
  mDepth := 0;
  while (mName <> '') and (mDepth < cMaxAncestors) do
  begin
    if FAncestry.FindClass(mName, mClass) then
    begin
      for mAncestor in mClass.Symbol.Ancestors do
      begin
        if (StartsText('IOTA', mAncestor) and ContainsText(mAncestor, 'Notifier')) or StartsText('INTA', mAncestor) then
        begin
          Exit(True);
        end;
      end;
    end;
    if SameText(mName, 'TObject') then
    begin
      Break;
    end;
    mName := FAncestry.ParentOf(mName);
    Inc(mDepth);
  end;
  Result := False;
end;

// Namen der Methoden, die in der Datei einem OnTimer zugewiesen werden: OnTimer := Timer1Timer bzw. := Self.Tick.
procedure TMainThreadEntryPoints.ReadTimerHandlers;
var
  mCode: TArray<Integer>;
  mTokens: TArray<TPascalToken>;
  mIndex, mLast: Integer;
begin
  FTimersRead := True;
  FTimerHandlers := nil;
  if FTree = nil then
  begin
    Exit;
  end;
  mTokens := FTree.Tokens;
  mCode := nil;
  for mIndex := 0 to High(mTokens) do
  begin
    if not (mTokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      mCode := mCode + [mIndex];
    end;
  end;
  for mIndex := 0 to High(mCode) - 2 do
  begin
    if SameText(mTokens[mCode[mIndex]].Text, 'OnTimer') and mTokens[mCode[mIndex + 1]].IsSymbol(':=') then
    begin
      // Der Name hinter der Zuweisung ist das letzte Glied der Kette A.B.C.
      mLast := mIndex + 2;
      while (mLast + 2 <= High(mCode)) and mTokens[mCode[mLast + 1]].IsSymbol('.') do
      begin
        Inc(mLast, 2);
      end;
      FTimerHandlers := FTimerHandlers + [mTokens[mCode[mLast]].Text];
    end;
  end;
end;

function TMainThreadEntryPoints.Timer(ARoutine: TSyntaxNode; const AOwner: string): Boolean;
begin
  if SameText(MethodPart(ARoutine.Name), 'Timer') and FAncestry.DescendsFrom(AOwner, 'TTimer') then
  begin
    Exit(True);
  end;
  if not FTimersRead then
  begin
    ReadTimerHandlers;
  end;
  Result := MatchText(MethodPart(ARoutine.Name), FTimerHandlers);
end;

function TMainThreadEntryPoints.IsEntry(ARoutine: TSyntaxNode): Boolean;
var
  mOwner: string;
begin
  mOwner := ClassPart(ARoutine.Name);
  if (mOwner = '') or IsThreadClass(FAncestry, FThreads, mOwner) then
  begin
    Exit(False);
  end;
  Result := ((TMainThreadEntry.Forms in FKinds) and IsFormClass(FAncestry, mOwner)) or
    ((TMainThreadEntry.Handlers in FKinds) and IsEventHandler(ARoutine)) or
    ((TMainThreadEntry.Timers in FKinds) and Timer(ARoutine, mOwner)) or
    ((TMainThreadEntry.Paint in FKinds) and MatchText(MethodPart(ARoutine.Name), cPaintMethods) and Control(mOwner)) or
    ((TMainThreadEntry.Notifiers in FKinds) and Notifier(mOwner));
end;

end.
