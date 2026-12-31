/// <summary>Erklärung „kein Zugriff auf Wert“ beim Debuggen ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Erklärung „kein Zugriff auf Wert“ beim Debuggen (#840), ohne VCL und Open
/// Tools API:
///   - Erkennen: Fehlertext des Debuggers gegen die bekannten Texte der IDE
///     (KnownTexts, deutsch und englisch; Teiltexte ohne Groß-/Kleinschreibung,
///     „*“ steht für beliebig viel). Die Liste wird hier gepflegt; eigene
///     Ergänzungen liest die IDE-Schicht aus
///     %LOCALAPPDATA%\Atlas\debug-unavailable.txt (eine je Zeile, „#“ leitet
///     einen Kommentar ein).
///   - Tatsachen: Startkonfiguration (Name, Debug-Informationen, lokale
///     Symbole, Optimierung, Debug-DCUs, beim Start festgehalten), ob der Halt
///     in Bibliothekscode liegt, und die Antwort von atlas/debugUnavailable
///     (Schalter D, L, O mit Herkunft, Routine, Lebensdauer, Korrekturen).
///     Stammt ein Schalter aus der .dproj oder der Vorgabe, gilt der Wert der
///     Startkonfiguration: Der Server kennt nur die aktive Konfiguration.
///   - Ursache in fester Reihenfolge, die erste zutreffende gewinnt:
///       1. Startkonfiguration ohne Debug-Informationen (Release),
///       2. $D- bzw. $L- an der Stelle,
///       3. $O+ (Variable vermutlich in einem Register; mit Hinweis, wenn sie
///          am Halt noch nicht oder nicht mehr gebraucht wird),
///       4. Lebensdauer überschritten oder noch nicht begonnen (vermutlich),
///       5. Routine ist inline,
///       6. Bibliotheksrahmen (RTL, VCL) ohne Debug-DCUs.
///     Ohne Treffer „Ursache unbekannt“ mit den geprüften Punkten.
///   - Korrekturen je Ursache: mit Debug neu starten, {$OPTIMIZATION OFF/ON}
///     um die Routine, {$O-} am Unit-Anfang, Debug-DCUs einschalten, zur
///     Direktive springen.
///   - Werttypen und Projektoptionen stehen in Atlas.IDE.Debugger.Debug.Contract.Unavailable.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.Unavailable;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.Debugger.Debug.Contract.Unavailable;

type
  TAtlasDebugUnavailable = record
  public const
    /// <summary>Bekannte Fehlertexte der IDE (Win32-Debugger und LLDB, deutsch und englisch). Hier pflegen.
    /// </summary>
    cKnownTexts: array[0..18] of string = (
      'inaccessible value',
      'inaccessible here due to optimization',
      'not accessible here due to optimization',
      'eliminated by linker',
      'optimized out',
      'variable not available',
      'value not available',
      'undeclared identifier',
      'no debug info',
      'kein zugriff',
      'nicht zugreifbar',
      'nicht zugänglich',
      'unzugänglich',
      'wegen der optimierung nicht',
      'aufgrund der optimierung nicht',
      'vom linker entfernt',
      'wegoptimiert',
      'wert nicht verfügbar',
      'undeklarierter bezeichner');
    cUserFileName = TAtlasUnavailableOptions.cUserFileName;
    cLifetimeNames: array[TAtlasValueLifetime] of string = ('unknown', 'unused', 'before', 'within', 'after');
  public
    /// <summary>Passt AText zu einem Muster („*“ = beliebig viel, ohne Groß-/Kleinschreibung)?</summary>
    class function MatchesPattern(const AText, APattern: string): Boolean; static;
    /// <summary>Ist AText ein bekannter Text für „kein Zugriff“ (KnownTexts oder AExtra)?</summary>
    class function IsUnavailable(const AText: string; const AExtra: TArray<string>): Boolean; static;
    /// <summary>Muster aus der Datei der Ergänzungen: eine je Zeile, ohne Leerzeilen und „#“-Kommentare.
    /// </summary>
    class function ParsePatterns(const AText: string): TArray<string>; static;
    /// <summary>Erster Bezeichner des Ausdrucks („Self.FList.Count“ → „Self“, „Kunden[I].Name“ → „Kunden“).
    /// </summary>
    class function RootName(const AExpression: string): string; static;
    /// <summary>Wert einer Projektoption als Schalter: '' = ADefault; false, 0 und „-“ = aus.</summary>
    class function OptionOn(const AValue: string; ADefault: Boolean): Boolean; static;
    /// <summary>Ursache, geprüfte Punkte und Korrekturen in der Reihenfolge oben.</summary>
    class function Explain(const AFacts: TAtlasUnavailableFacts): TAtlasUnavailableExplanation; static;
    /// <summary>Vorschau einer Textkorrektur: je Einfügung „Zeile n: Text“ (1-basiert).</summary>
    class function PreviewLines(const AEdit: TLspWorkspaceEdit): TArray<string>; static;
    /// <summary>Antwort von atlas/debugUnavailable in AFacts übernehmen; null oder Unlesbares lässt Server False.
    /// </summary>
    class procedure ReadServer(var AFacts: TAtlasUnavailableFacts; const AValue: TJSONValue); static;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Plugin.Lsp.WorkspaceEdits;

const
  cSwitchSources: array[TAtlasSwitchSource] of string = ('default', 'project', 'directive', 'include');
  // Zeichen darüber zählen als Buchstaben (Unicode-Bezeichner).
  cLastAscii = 127;

function SourceOf(const AText: string): TAtlasSwitchSource;
var
  mSource: TAtlasSwitchSource;
begin
  Result := TAtlasSwitchSource.Default;
  for mSource := Low(TAtlasSwitchSource) to High(TAtlasSwitchSource) do
  begin
    if cSwitchSources[mSource] = AText then
    begin
      Result := mSource;
    end;
  end;
end;

function LifetimeOf(const AText: string): TAtlasValueLifetime;
var
  mLifetime: TAtlasValueLifetime;
begin
  Result := TAtlasValueLifetime.Unknown;
  for mLifetime := Low(TAtlasValueLifetime) to High(TAtlasValueLifetime) do
  begin
    if TAtlasDebugUnavailable.cLifetimeNames[mLifetime] = AText then
    begin
      Result := mLifetime;
    end;
  end;
end;

function SwitchOf(AEntry: TJSONObject): TAtlasUnavailableSwitch;
var
  mOrigin: TJSONObject;
begin
  Result := Default(TAtlasUnavailableSwitch);
  Result.Line := -1;
  Result.Known := True;
  Result.Value := AEntry.GetValue<string>('value', '');
  if AEntry.TryGetValue<TJSONObject>('origin', mOrigin) then
  begin
    Result.Source := SourceOf(mOrigin.GetValue<string>('kind', ''));
    Result.OriginText := mOrigin.GetValue<string>('text', '');
    Result.FileName := mOrigin.GetValue<string>('file', '');
    Result.Line := mOrigin.GetValue<Integer>('line', -1);
  end;
end;

function IsIdentifierChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (Ord(AChar) > cLastAscii);
end;

type
  /// <summary>Prüft die Ursachen der Reihe nach; jede Stufe meldet True, wenn sie die Ursache gefunden hat.</summary>
  TUnavailableExplainer = record
  private
    FFacts: TAtlasUnavailableFacts;
    FNoSwitch: TAtlasUnavailableSwitch;
    /// <summary>Wirksamer Stand eines Schalters: Direktive aus dem Server, sonst die Startkonfiguration, sonst
    /// der Server.</summary>
    function IsOn(const ASwitch: TAtlasUnavailableSwitch; const ALaunchValue: string; ADefault: Boolean): Boolean;
    procedure Check(ACheck: TAtlasUnavailableCheck);
    procedure Fix(AFix: TAtlasUnavailableFix);
    procedure OptimizationFixes;
    procedure Found(ACause: TAtlasUnavailableCause; const ASwitch: TAtlasUnavailableSwitch);
    /// <summary>Ursache an einem Schalter: Direktive zeigen oder mit Debug-Informationen neu starten.</summary>
    procedure FoundSwitch(ACause: TAtlasUnavailableCause; const ASwitch: TAtlasUnavailableSwitch);
    function ReleaseBuild: Boolean;
    function Symbols: Boolean;
    function Optimization: Boolean;
    function Lifetime: Boolean;
    function InlineRoutine: Boolean;
    function LibraryFrame: Boolean;
  public
    Explanation: TAtlasUnavailableExplanation;
    class function Create(const AFacts: TAtlasUnavailableFacts): TUnavailableExplainer; static;
    procedure Run;
  end;

{ TUnavailableExplainer }

function TUnavailableExplainer.IsOn(const ASwitch: TAtlasUnavailableSwitch; const ALaunchValue: string;
  ADefault: Boolean): Boolean;
begin
  if ASwitch.Known and ((ASwitch.Source = TAtlasSwitchSource.Directive) or
    (ASwitch.Source = TAtlasSwitchSource.Include)) then
  begin
    Result := ASwitch.Value <> '-';
  end
  else if FFacts.Launch.Known then
  begin
    Result := TAtlasDebugUnavailable.OptionOn(ALaunchValue, ADefault);
  end
  else if ASwitch.Known then
  begin
    Result := ASwitch.Value <> '-';
  end
  else
  begin
    Result := ADefault;
  end;
end;

procedure TUnavailableExplainer.Check(ACheck: TAtlasUnavailableCheck);
begin
  Explanation.Checked := Explanation.Checked + [ACheck];
end;

procedure TUnavailableExplainer.Fix(AFix: TAtlasUnavailableFix);
begin
  if not Explanation.HasFix(AFix) then
  begin
    Explanation.Fixes := Explanation.Fixes + [AFix];
  end;
end;

procedure TUnavailableExplainer.OptimizationFixes;
begin
  if not FFacts.RoutineEdit.IsEmpty then
  begin
    Fix(TAtlasUnavailableFix.RoutineOptimization);
  end;
  if not FFacts.UnitEdit.IsEmpty then
  begin
    Fix(TAtlasUnavailableFix.UnitOptimization);
  end;
  if FFacts.Optimization.IsDirective then
  begin
    Fix(TAtlasUnavailableFix.ShowDirective);
  end;
end;

procedure TUnavailableExplainer.Found(ACause: TAtlasUnavailableCause; const ASwitch: TAtlasUnavailableSwitch);
begin
  Explanation.Cause := ACause;
  Explanation.Switch := ASwitch;
end;

procedure TUnavailableExplainer.FoundSwitch(ACause: TAtlasUnavailableCause; const ASwitch: TAtlasUnavailableSwitch);
begin
  Found(ACause, ASwitch);
  if ASwitch.IsDirective then
  begin
    Fix(TAtlasUnavailableFix.ShowDirective);
  end
  else
  begin
    Fix(TAtlasUnavailableFix.RestartWithDebug);
  end;
end;

function TUnavailableExplainer.ReleaseBuild: Boolean;
begin
  // 1. Start ohne Debug-Informationen (Release).
  Check(TAtlasUnavailableCheck.Configuration);
  Result := FFacts.Launch.Known and not TAtlasDebugUnavailable.OptionOn(FFacts.Launch.DebugInfo, True);
  if Result then
  begin
    Found(TAtlasUnavailableCause.ReleaseBuild, FNoSwitch);
    Fix(TAtlasUnavailableFix.RestartWithDebug);
  end;
end;

function TUnavailableExplainer.Symbols: Boolean;
begin
  // 2. $D- oder $L- an der Stelle; lokale Symbole zählen nur für lokale Namen.
  Check(TAtlasUnavailableCheck.Symbols);
  Result := True;
  if not IsOn(FFacts.DebugInfo, FFacts.Launch.DebugInfo, True) then
  begin
    FoundSwitch(TAtlasUnavailableCause.NoDebugInfo, FFacts.DebugInfo);
  end
  else if (FFacts.Local or not FFacts.Server) and not IsOn(FFacts.LocalSymbols, FFacts.Launch.LocalSymbols,
    True) then
  begin
    FoundSwitch(TAtlasUnavailableCause.NoLocalSymbols, FFacts.LocalSymbols);
  end
  else
  begin
    Result := False;
  end;
end;

function TUnavailableExplainer.Optimization: Boolean;
begin
  // 3. Optimierung: nur lokale Namen liegen in Registern (ohne Server unbekannt, dann zählt es).
  Check(TAtlasUnavailableCheck.Optimization);
  Result := (FFacts.Local or not FFacts.Server) and IsOn(FFacts.Optimization, FFacts.Launch.Optimization, True);
  if Result then
  begin
    Found(TAtlasUnavailableCause.Optimization, FFacts.Optimization);
    if FFacts.Lifetime in [TAtlasValueLifetime.Unused, TAtlasValueLifetime.Before, TAtlasValueLifetime.After] then
    begin
      Explanation.Lifetime := FFacts.Lifetime;
    end;
    OptimizationFixes;
  end;
end;

function TUnavailableExplainer.Lifetime: Boolean;
begin
  // 4. Lebensdauer: am Halt noch nicht oder nicht mehr gebraucht (Näherung des Servers).
  Check(TAtlasUnavailableCheck.Lifetime);
  Result := FFacts.Local and (FFacts.Lifetime in [TAtlasValueLifetime.Unused, TAtlasValueLifetime.Before,
    TAtlasValueLifetime.After]);
  if Result then
  begin
    Found(TAtlasUnavailableCause.Lifetime, FNoSwitch);
    Explanation.Lifetime := FFacts.Lifetime;
  end;
end;

function TUnavailableExplainer.InlineRoutine: Boolean;
begin
  // 5. inline-Routine.
  Check(TAtlasUnavailableCheck.InlineRoutine);
  Result := FFacts.RoutineInline;
  if Result then
  begin
    Found(TAtlasUnavailableCause.InlineRoutine, FNoSwitch);
  end;
end;

function TUnavailableExplainer.LibraryFrame: Boolean;
begin
  // 6. Bibliotheksrahmen ohne Debug-DCUs.
  Check(TAtlasUnavailableCheck.LibraryFrame);
  Result := FFacts.LibraryFrame and not TAtlasDebugUnavailable.OptionOn(FFacts.Launch.DebugDcus, False);
  if Result then
  begin
    Found(TAtlasUnavailableCause.LibraryFrame, FNoSwitch);
    Fix(TAtlasUnavailableFix.DebugDcus);
  end;
end;

class function TUnavailableExplainer.Create(const AFacts: TAtlasUnavailableFacts): TUnavailableExplainer;
begin
  Result.FFacts := AFacts;
  Result.FNoSwitch := Default(TAtlasUnavailableSwitch);
  Result.FNoSwitch.Line := -1;
  Result.Explanation := Default(TAtlasUnavailableExplanation);
  Result.Explanation.RoutineName := AFacts.RoutineName;
  Result.Explanation.Configuration := AFacts.Launch.Configuration;
  Result.Explanation.Switch := Result.FNoSwitch;
end;

procedure TUnavailableExplainer.Run;
var
  mDone: Boolean;
begin
  mDone := ReleaseBuild;
  if not mDone then
  begin
    mDone := Symbols;
  end;
  if not mDone then
  begin
    mDone := Optimization;
  end;
  if not mDone then
  begin
    mDone := Lifetime;
  end;
  if not mDone then
  begin
    mDone := InlineRoutine;
  end;
  if not mDone then
  begin
    LibraryFrame;
  end;
end;

procedure ReadSwitches(var AFacts: TAtlasUnavailableFacts; ARoot: TJSONObject);
var
  mSwitches: TJSONArray;
  mItem: TJSONValue;
  mName: string;
begin
  if not ARoot.TryGetValue<TJSONArray>('switches', mSwitches) then
  begin
    Exit;
  end;
  for mItem in mSwitches do
  begin
    if mItem is TJSONObject then
    begin
      mName := TJSONObject(mItem).GetValue<string>('name', '');
      if mName = 'D' then
      begin
        AFacts.DebugInfo := SwitchOf(TJSONObject(mItem));
      end
      else if mName = 'L' then
      begin
        AFacts.LocalSymbols := SwitchOf(TJSONObject(mItem));
      end
      else if mName = 'O' then
      begin
        AFacts.Optimization := SwitchOf(TJSONObject(mItem));
      end;
    end;
  end;
end;

procedure ReadFixes(var AFacts: TAtlasUnavailableFacts; ARoot: TJSONObject);
var
  mFixes, mEdit: TJSONObject;
begin
  if not ARoot.TryGetValue<TJSONObject>('fixes', mFixes) then
  begin
    Exit;
  end;
  if mFixes.TryGetValue<TJSONObject>('routineOptimization', mEdit) then
  begin
    AFacts.RoutineEdit := TLspWorkspaceEditReader.FromJson(mEdit);
  end;
  if mFixes.TryGetValue<TJSONObject>('unitOptimization', mEdit) then
  begin
    AFacts.UnitEdit := TLspWorkspaceEditReader.FromJson(mEdit);
  end;
end;

{ TAtlasDebugUnavailable }

class function TAtlasDebugUnavailable.MatchesPattern(const AText, APattern: string): Boolean;
var
  mText: string;
  mPart: string;
  mFrom, mFound: Integer;
begin
  Result := False;
  if Trim(APattern) = '' then
  begin
    Exit;
  end;
  mText := AnsiLowerCase(AText);
  mFrom := 1;
  for mPart in AnsiLowerCase(Trim(APattern)).Split(['*']) do
  begin
    if mPart = '' then
    begin
      Continue;
    end;
    mFound := PosEx(mPart, mText, mFrom);
    if mFound = 0 then
    begin
      Exit;
    end;
    mFrom := mFound + Length(mPart);
  end;
  Result := True;
end;

class function TAtlasDebugUnavailable.IsUnavailable(const AText: string; const AExtra: TArray<string>): Boolean;
var
  mPattern: string;
begin
  Result := False;
  if Trim(AText) = '' then
  begin
    Exit;
  end;
  for mPattern in cKnownTexts do
  begin
    if MatchesPattern(AText, mPattern) then
    begin
      Exit(True);
    end;
  end;
  for mPattern in AExtra do
  begin
    if MatchesPattern(AText, mPattern) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasDebugUnavailable.ParsePatterns(const AText: string): TArray<string>;
var
  mLine, mPattern: string;
  mComment: Integer;
begin
  Result := nil;
  for mLine in AText.Split([#13#10, #10, #13]) do
  begin
    mPattern := mLine;
    mComment := Pos('#', mPattern);
    if mComment > 0 then
    begin
      mPattern := Copy(mPattern, 1, mComment - 1);
    end;
    mPattern := Trim(mPattern);
    if mPattern <> '' then
    begin
      Result := Result + [mPattern];
    end;
  end;
end;

class function TAtlasDebugUnavailable.RootName(const AExpression: string): string;
var
  mStart, mStop: Integer;
begin
  mStart := 1;
  while (mStart <= Length(AExpression)) and not IsIdentifierChar(AExpression[mStart]) do
  begin
    Inc(mStart);
  end;
  mStop := mStart;
  while (mStop <= Length(AExpression)) and IsIdentifierChar(AExpression[mStop]) do
  begin
    Inc(mStop);
  end;
  Result := Copy(AExpression, mStart, mStop - mStart);
end;

class function TAtlasDebugUnavailable.OptionOn(const AValue: string; ADefault: Boolean): Boolean;
var
  mValue: string;
begin
  mValue := Trim(AValue);
  if mValue = '' then
  begin
    Result := ADefault;
  end
  else
  begin
    Result := not (SameText(mValue, 'false') or (mValue = '0') or (mValue = '-') or SameText(mValue, 'off'));
  end;
end;

class function TAtlasDebugUnavailable.Explain(const AFacts: TAtlasUnavailableFacts): TAtlasUnavailableExplanation;
var
  mExplainer: TUnavailableExplainer;
begin
  mExplainer := TUnavailableExplainer.Create(AFacts);
  mExplainer.Run;
  Result := mExplainer.Explanation;
end;

class function TAtlasDebugUnavailable.PreviewLines(const AEdit: TLspWorkspaceEdit): TArray<string>;
var
  mFileEdits: TLspFileEdits;
  mEdit: TLspTextEdit;
  mText: string;
begin
  Result := nil;
  for mFileEdits in AEdit.Files do
  begin
    for mEdit in mFileEdits.Edits do
    begin
      mText := Trim(StringReplace(StringReplace(mEdit.NewText, #13#10, ' ', [rfReplaceAll]), #10, ' ',
        [rfReplaceAll]));
      Result := Result + [Format('%d: %s', [mEdit.StartPos.Line + 1, mText])];
    end;
  end;
end;

class procedure TAtlasDebugUnavailable.ReadServer(var AFacts: TAtlasUnavailableFacts; const AValue: TJSONValue);
var
  mRoot, mRoutine, mVariable: TJSONObject;
begin
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mRoot := TJSONObject(AValue);
  AFacts.Server := True;
  ReadSwitches(AFacts, mRoot);
  if mRoot.TryGetValue<TJSONObject>('routine', mRoutine) then
  begin
    AFacts.RoutineName := mRoutine.GetValue<string>('name', '');
    AFacts.RoutineInline := mRoutine.GetValue<Boolean>('inline', False);
  end;
  if mRoot.TryGetValue<TJSONObject>('variable', mVariable) then
  begin
    AFacts.Local := mVariable.GetValue<Boolean>('local', False);
    AFacts.Parameter := mVariable.GetValue<Boolean>('parameter', False);
    AFacts.FirstUse := mVariable.GetValue<Integer>('firstUse', -1);
    AFacts.LastUse := mVariable.GetValue<Integer>('lastUse', -1);
    AFacts.Lifetime := LifetimeOf(mVariable.GetValue<string>('lifetime', ''));
  end;
  ReadFixes(AFacts, mRoot);
end;

end.
