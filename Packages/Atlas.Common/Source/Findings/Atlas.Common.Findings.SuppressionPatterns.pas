/// <summary>Findet Muster in Unterdrückungen und Baseline (#2614) und schlägt je Gruppe eine Verbesserung der Regel
/// vor.</summary>
/// <remarks>
/// Muster in Unterdrückungen und Baseline (#2614): Wird eine Regel immer wieder an derselben Art Stelle unterdrückt
/// (lsp-ignore, auch mit Begründung nach "--") oder in die Baseline gelegt, ist die Regel zu grob oder es fehlt eine
/// Ausnahme. Der Bericht gruppiert die Stellen einer Regel nach gemeinsamen Merkmalen und schlägt je Gruppe vor, was
/// helfen würde. Kommandozeile: --check Ziel --suppression-patterns [--min-pattern-size N].
/// - Sammeln: je Datei die Zeilen der Kommentare (AddSuppressions) und die Treffer, die die Baseline verbirgt
///   (AddBaselined); der Baseline-Eintrag selbst trägt keine Zeile, der Treffer dahinter schon.
/// - Merkmale: SuppressionPatterns.Features, aus dem Syntaxbaum und der Zeile.
/// - Gruppieren: Durchgänge von spezifisch zu allgemein (Handler und Zugriff und Begründung, Handler und Zugriff,
///   Aufruf und Zahl, Zahl, Aufruf, Begründung, Ordner); jeder Durchgang nimmt nur Fälle, die noch in keiner Gruppe
///   sind, und nur Gruppen ab der Mindestgröße (Vorgabe 10). Der Rest steht als "ohne gemeinsames Muster".
/// - Vorschlag je Gruppe: Zahlen in die Option "allowed", Pfade in "exclude" (beide nur als "Übernehmen", wenn die
///   Regel
///   die Option hat), für Handler eine neue Option der Regel (Aufgabe für Atlas, keine Einstellung) und sonst
///   "Muster als Fehlalarm melden". Ob eine Regel eine Option hat und was ihre Vorgabe ist, fragt der Bericht über
///   TPatternOptionLookup.
/// Reine Logik ohne Dateizugriff; Ausgabe als Text oder JSON.</remarks>
unit Atlas.Common.Findings.SuppressionPatterns;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Internals.SuppressionPatterns.Features;

const
  /// <summary>Kleinste Gruppe, die im Bericht erscheint.</summary>
  cDefaultMinPatternSize = 10;
  /// <summary>So viele Beispielstellen je Gruppe.</summary>
  cPatternExamples = 3;

{$SCOPEDENUMS ON}

type
  TPatternSource = (Suppression, Baseline);

  /// <summary>Was ein Vorschlag meint.</summary>
  TPatternSuggestionKind = (None, Option, Exclude, NewOption, ReportFalseAlarm);

{$SCOPEDENUMS OFF}

type

  TPatternSuggestion = record
    Kind: TPatternSuggestionKind;
    /// <summary>Name der Option (allowed, exclude, bei NewOption der Vorschlag für den Namen).</summary>
    Option: string;
    /// <summary>Was in die Option kommt (Zahlen, Pfadmuster); leer bei NewOption und ReportFalseAlarm.</summary>
    Values: TArray<string>;
    /// <summary>"Übernehmen" ist möglich: Die Regel hat die Option schon. Sonst nur "Als Issue-Text kopieren".
    /// </summary>
    Applicable: Boolean;
    /// <summary>Vorgabe der Option im Regelkatalog als JSON-Text ('' = keine): Zu ihr kommen die Werte hinzu, wenn
    /// atlas.json die Option noch nicht setzt.</summary>
    DefaultJson: string;
    Text: string;
  end;

  TPatternExample = record
    Path: string;
    /// <summary>Zeile ab 0; -1 bei einer Unterdrückung für die ganze Datei.</summary>
    Line: Integer;
  end;

  TPatternGroup = record
    /// <summary>Merkmale, nach denen gruppiert wurde (shape=result|access=file-read), unabhängig von der Sprache.
    /// </summary>
    Key: string;
    Title: string;
    Count: Integer;
    Suppressions: Integer;
    Baselined: Integer;
    Examples: TArray<TPatternExample>;
    Suggestion: TPatternSuggestion;
  end;

  TRulePatterns = record
    Rule: string;
    Total: Integer;
    Suppressions: Integer;
    Baselined: Integer;
    Groups: TArray<TPatternGroup>;
    /// <summary>Fälle ohne gemeinsames Muster.</summary>
    Rest: Integer;
  end;

  /// <summary>Die Einstellung AOption einer Regel im Regelkatalog.</summary>
  TPatternOption = record
    Exists: Boolean;
    /// <summary>Vorgabe als JSON-Text; '' = keine.</summary>
    DefaultJson: string;
  end;

  /// <summary>Hat die Regel ARule die Einstellung AOption (aus dem Regelkatalog; "exclude" hat jede)?</summary>
  TPatternOptionLookup = reference to function(const ARule, AOption: string): TPatternOption;

  TSuppressionCase = record
    Rule: string;
    Source: TPatternSource;
    Path: string;
    Line: Integer;
    Features: TSuppressionFeatures;
    Area: string;
  end;

  TSuppressionPatterns = class
  private
    FCases: TList<TSuppressionCase>;
    FMinSize: Integer;
    FFiles: Integer;
    /// <summary>Nimmt eine Stelle auf: Regel klein, Pfad mit "/", Bereich aus dem Pfad (AreaOf) und die
    /// Merkmale.</summary>
    procedure AddCase(const ARule, APath: string; ASource: TPatternSource; ALine: Integer;
      const AFeatures: TSuppressionFeatures);
  public
    /// <summary>AMinSize ist die Mindestzahl an Fällen je Regel für den Bericht; unter 1 gilt die Vorgabe 10.</summary>
    constructor Create(AMinSize: Integer);
    destructor Destroy; override;
    /// <summary>Zählt die Unterdrückungskommentare in AText (Datei APath, relativ, mit '/').</summary>
    procedure AddSuppressions(const APath, AText: string);
    /// <summary>Zählt die Treffer, die die Baseline in AText verbirgt (die Marken mit Zustand "unverändert").
    /// </summary>
    procedure AddBaselined(const APath, AText: string; const AMarks: TArray<TBaselineMark>);
    /// <summary>Gruppen je Regel, die meisten Fälle zuerst; nur Regeln mit mindestens der Mindestzahl an Fällen.
    /// </summary>
    function Report(const ALookup: TPatternOptionLookup): TArray<TRulePatterns>;
    /// <summary>Text oder JSON (SARIF wird wie JSON behandelt).</summary>
    function Render(AFormat: TFindingsFormat; const ALookup: TPatternOptionLookup): string;
    /// <summary>Mindestzahl an Fällen, ab der eine Regel im Bericht erscheint (mindestens 1).</summary>
    property MinSize: Integer read FMinSize;
    /// <summary>Anzahl der ausgewerteten Dateien.</summary>
    property FileCount: Integer read FFiles;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Findings.Suppressions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Configuration.RuleAliases;

{$SCOPEDENUMS ON}

type
  TPatternText = (
    RuleHeader, Rest, Example, ShapeEmpty, ShapeExit, ShapeContinue, ShapeBreak, ShapeResult, ShapeOther,
    AccessFileRead, AccessFileWrite, AccessParse, ContextThread, ValueIn, ValueOnly, CallOnly, ReasonText, AreaText,
    SuggestAllowed, SuggestExclude, SuggestNewOption, SuggestReport, GroupLine, SummaryLine);

const
  cTexts: array[TPatternText] of TAtlasText = (
    (De: 'Muster in Unterdrückungen · %s (%d Unterdrückungen, %d in der Baseline)';
     En: 'Patterns in suppressions · %s (%d suppressions, %d in the baseline)'),
    (De: '%5d  Rest ohne gemeinsames Muster'; En: '%5d  rest without a common pattern'),
    (De: '        z. B. %s:%d'; En: '        e.g. %s:%d'),
    (De: 'leerer Handler'; En: 'empty handler'),
    (De: 'Handler mit Exit'; En: 'handler with Exit'),
    (De: 'Handler mit Continue'; En: 'handler with Continue'),
    (De: 'Handler mit Break'; En: 'handler with Break'),
    (De: 'Handler mit Vorgabewert (Result := …)'; En: 'handler with a default value (Result := …)'),
    (De: 'Handler mit anderem Rumpf'; En: 'handler with another body'),
    (De: 'beim Lesen einer Datei'; En: 'when reading a file'),
    (De: 'beim Schreiben oder Löschen einer Datei'; En: 'when writing or deleting a file'),
    (De: 'beim Auswerten von Text'; En: 'when parsing text'),
    (De: 'in Execute eines Threads'; En: 'in Execute of a thread'),
    (De: 'Zahl %s im Aufruf %s'; En: 'number %s in the call %s'),
    (De: 'Zahl %s'; En: 'number %s'),
    (De: 'Aufruf %s'; En: 'call %s'),
    (De: 'Begründung „%s“'; En: 'reason "%s"'),
    (De: 'Ordner %s'; En: 'folder %s'),
    (De: 'Vorschlag: %s in die Option „allowed“ aufnehmen'; En: 'Suggestion: add %s to the option "allowed"'),
    (De: 'Vorschlag: Pfadausnahme „exclude“ für %s'; En: 'Suggestion: path exception "exclude" for %s'),
    (De: 'Vorschlag: neue Option „%s“ (Aufgabe für Atlas, noch keine Einstellung)';
     En: 'Suggestion: new option "%s" (a task for Atlas, not a setting yet)'),
    (De: 'Vorschlag: Muster als Fehlalarm melden'; En: 'Suggestion: report the pattern as a false alarm'),
    (De: '%5d  %s'; En: '%5d  %s'),
    (De: '%d Dateien ausgewertet, %d Regeln mit Mustern'; En: '%d files evaluated, %d rules with patterns'));

type
  /// <summary>Ein Durchgang des Gruppierens: Merkmale, die gleich sein müssen.</summary>
  TPass = (HandlerReason, Handler, CallValue, ValueOnly, CallOnly, ReasonOnly, AreaOnly);

{$SCOPEDENUMS OFF}

type
  TFeatureKey = record
    Key: string;
    Valid: Boolean;
  end;

  TNewOption = record
    Rule, Access, Option: string;
  end;

const
  cPasses: array[0..6] of TPass = (TPass.HandlerReason, TPass.Handler, TPass.CallValue, TPass.ValueOnly,
    TPass.CallOnly, TPass.ReasonOnly, TPass.AreaOnly);
  /// <summary>Neue Optionen, die Atlas den Regeln anbieten könnte: Regel, Zugriff (oder '') und Name.</summary>
  cNewOptions: array[0..1] of TNewOption = (
    (Rule: 'catch-all-without-raise'; Access: 'file-read'; Option: 'allowFileReadFallback'),
    (Rule: 'catch-all-without-raise'; Access: 'thread-execute'; Option: 'allowThreadBoundary'));

function Join(const ALeft, ARight: string): string;
begin
  if ALeft = '' then
  begin
    Result := ARight;
  end
  else if ARight = '' then
  begin
    Result := ALeft;
  end
  else
  begin
    Result := ALeft + ' ' + ARight;
  end;
end;

function PassKey(APass: TPass; const ACase: TSuppressionCase): TFeatureKey;
var
  F: TSuppressionFeatures;
begin
  F := ACase.Features;
  Result.Key := '';
  Result.Valid := False;
  case APass of
    TPass.HandlerReason:
      begin
        Result.Valid := (F.Shape <> '') and (F.Reason <> '');
        Result.Key := 'shape=' + F.Shape + '|access=' + F.Access + '|reason=' + F.Reason;
      end;
    TPass.Handler:
      begin
        Result.Valid := F.Shape <> '';
        Result.Key := 'shape=' + F.Shape + '|access=' + F.Access;
      end;
    TPass.CallValue:
      begin
        // Nur mit "#" steht die Zahl im Aufruf.
        Result.Valid := (Pos('#', F.Call) > 0) and (F.Value <> '');
        Result.Key := 'call=' + F.Call + '|value=' + F.Value;
      end;
    TPass.ValueOnly:
      begin
        Result.Valid := F.Value <> '';
        Result.Key := 'value=' + F.Value;
      end;
    TPass.CallOnly:
      begin
        Result.Valid := F.Call <> '';
        Result.Key := 'call=' + F.Call;
      end;
    TPass.ReasonOnly:
      begin
        Result.Valid := F.Reason <> '';
        Result.Key := 'reason=' + F.Reason;
      end;
    TPass.AreaOnly:
      begin
        Result.Valid := ACase.Area <> '';
        Result.Key := 'area=' + ACase.Area;
      end;
  end;
end;

function ShapeText(const AShape: string): string;
begin
  if AShape = 'empty' then
  begin
    Result := cTexts[TPatternText.ShapeEmpty].Text;
  end
  else if AShape = 'exit' then
  begin
    Result := cTexts[TPatternText.ShapeExit].Text;
  end
  else if AShape = 'continue' then
  begin
    Result := cTexts[TPatternText.ShapeContinue].Text;
  end
  else if AShape = 'break' then
  begin
    Result := cTexts[TPatternText.ShapeBreak].Text;
  end
  else if AShape = 'result' then
  begin
    Result := cTexts[TPatternText.ShapeResult].Text;
  end
  else
  begin
    Result := cTexts[TPatternText.ShapeOther].Text;
  end;
end;

function AccessText(const AAccess: string): string;
begin
  Result := '';
  if AAccess = 'file-read' then
  begin
    Result := cTexts[TPatternText.AccessFileRead].Text;
  end
  else if AAccess = 'file-write' then
  begin
    Result := cTexts[TPatternText.AccessFileWrite].Text;
  end
  else if AAccess = 'parse' then
  begin
    Result := cTexts[TPatternText.AccessParse].Text;
  end;
end;

/// <summary>Wörter, die mindestens drei Viertel der Begründungen enthalten (höchstens vier, in der Reihenfolge ihres
/// ersten Auftretens), wenn mindestens die Hälfte der ACases überhaupt eine Begründung trägt; sonst ''.</summary>
function CommonWords(const AReasons: TArray<string>; ACases: Integer): string;
var
  mCounts: TDictionary<string, Integer>;
  mSeen, mListed: TDictionary<string, Boolean>;
  mWords: TList<string>;
  mReason, mWord: string;
  mCount: Integer;
begin
  Result := '';
  if (Length(AReasons) = 0) or (Length(AReasons) * 2 < ACases) then
  begin
    Exit;
  end;
  mCounts := TDictionary<string, Integer>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  mListed := TDictionary<string, Boolean>.Create;
  mWords := TList<string>.Create;
  try
    for mReason in AReasons do
    begin
      mSeen.Clear;
      for mWord in SplitString(mReason, ' ') do
      begin
        if (mWord <> '') and not mSeen.ContainsKey(mWord) then
        begin
          mSeen.Add(mWord, True);
          if not mCounts.TryGetValue(mWord, mCount) then
          begin
            mCount := 0;
          end;
          mCounts.AddOrSetValue(mWord, mCount + 1);
          if (mWords.Count < 4) and not mListed.ContainsKey(mWord) then
          begin
            mListed.Add(mWord, True);
            mWords.Add(mWord);
          end;
        end;
      end;
    end;
    for mWord in mWords.ToArray do
    begin
      if mCounts[mWord] * 4 < Length(AReasons) * 3 then
      begin
        mWords.Remove(mWord);
      end;
    end;
    Result := string.Join(' ', mWords.ToArray);
  finally
    mWords.Free;
    mListed.Free;
    mSeen.Free;
    mCounts.Free;
  end;
end;

/// <summary>Beschreibung der Gruppe aus den Merkmalen des ersten Falls (alle Fälle teilen die Merkmale des
/// Durchgangs) und ihrer gemeinsamen Eigenschaften.</summary>
function GroupTitle(APass: TPass; const AFirst: TSuppressionCase; AAllThread: Boolean;
  const ACommonReason: string): string;
var
  F: TSuppressionFeatures;
begin
  F := AFirst.Features;
  Result := '';
  case APass of
    TPass.HandlerReason, TPass.Handler:
      begin
        Result := Join(ShapeText(F.Shape), AccessText(F.Access));
        if AAllThread then
        begin
          Result := Join(Result, cTexts[TPatternText.ContextThread].Text);
        end;
        if ACommonReason <> '' then
        begin
          Result := Join(Result, '(' + cTexts[TPatternText.ReasonText].Fmt([ACommonReason]) + ')');
        end;
      end;
    TPass.CallValue:
      begin
        Result := cTexts[TPatternText.ValueIn].Fmt([F.Value, F.Call]);
      end;
    TPass.ValueOnly:
      begin
        Result := cTexts[TPatternText.ValueOnly].Fmt([F.Value]);
      end;
    TPass.CallOnly:
      begin
        Result := cTexts[TPatternText.CallOnly].Fmt([F.Call]);
      end;
    TPass.ReasonOnly:
      begin
        Result := cTexts[TPatternText.ReasonText].Fmt([F.Reason]);
      end;
    TPass.AreaOnly:
      begin
        Result := cTexts[TPatternText.AreaText].Fmt([AFirst.Area]);
      end;
  end;
end;

function NewOptionFor(const ARule: string; const AFirst: TSuppressionCase; AAllThread: Boolean;
  out AOption: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  AOption := '';
  for I := 0 to High(cNewOptions) do
  begin
    if cNewOptions[I].Rule <> ARule then
    begin
      Continue;
    end;
    if ((cNewOptions[I].Access = 'thread-execute') and AAllThread) or
      ((cNewOptions[I].Access = AFirst.Features.Access) and (AFirst.Features.Access <> '') and
       (AFirst.Features.Shape <> 'other') and (AFirst.Features.Shape <> '')) then
    begin
      AOption := cNewOptions[I].Option;
      Exit(True);
    end;
  end;
end;

/// <summary>Die Einstellung AOption von ARule; ohne ALookup gibt es keine.</summary>
function LookupOf(const ALookup: TPatternOptionLookup; const ARule, AOption: string): TPatternOption;
begin
  Result := Default(TPatternOption);
  if Assigned(ALookup) then
  begin
    Result := ALookup(ARule, AOption);
  end;
end;

/// <summary>Zahlen der Fälle in die Option "allowed", wenn die Regel sie hat.</summary>
function AllowedSuggestion(const ARule: string; const ACases: TArray<TSuppressionCase>;
  const ALookup: TPatternOptionLookup; var ASuggestion: TPatternSuggestion): Boolean;
var
  mOption: TPatternOption;
  mValues: TList<string>;
  mTaken: TDictionary<string, Boolean>;
  mCase: TSuppressionCase;
begin
  mOption := LookupOf(ALookup, ARule, 'allowed');
  Result := mOption.Exists;
  if not Result then
  begin
    Exit;
  end;
  mValues := TList<string>.Create;
  mTaken := TDictionary<string, Boolean>.Create;
  try
    for mCase in ACases do
    begin
      if not mTaken.ContainsKey(mCase.Features.Value) then
      begin
        mTaken.Add(mCase.Features.Value, True);
        mValues.Add(mCase.Features.Value);
      end;
    end;
    ASuggestion.Kind := TPatternSuggestionKind.Option;
    ASuggestion.Option := 'allowed';
    ASuggestion.Values := mValues.ToArray;
    ASuggestion.Applicable := True;
    ASuggestion.DefaultJson := mOption.DefaultJson;
    ASuggestion.Text := cTexts[TPatternText.SuggestAllowed].Fmt([string.Join(', ', ASuggestion.Values)]);
  finally
    mTaken.Free;
    mValues.Free;
  end;
end;

function Suggestion(const ARule: string; APass: TPass; const ACases: TArray<TSuppressionCase>; AAllThread: Boolean;
  const ALookup: TPatternOptionLookup): TPatternSuggestion;
var
  mOption: string;
begin
  Result := Default(TPatternSuggestion);
  Result.Kind := TPatternSuggestionKind.ReportFalseAlarm;
  Result.Text := cTexts[TPatternText.SuggestReport].Text;
  if (APass in [TPass.CallValue, TPass.ValueOnly]) and AllowedSuggestion(ARule, ACases, ALookup, Result) then
  begin
    Exit;
  end;
  if (APass in [TPass.HandlerReason, TPass.Handler]) and NewOptionFor(ARule, ACases[0], AAllThread, mOption) then
  begin
    Result.Kind := TPatternSuggestionKind.NewOption;
    Result.Option := mOption;
    Result.Applicable := LookupOf(ALookup, ARule, mOption).Exists;
    Result.Text := cTexts[TPatternText.SuggestNewOption].Fmt([mOption]);
  end
  else if (APass = TPass.AreaOnly) and LookupOf(ALookup, ARule, 'exclude').Exists then
  begin
    Result.Kind := TPatternSuggestionKind.Exclude;
    Result.Option := 'exclude';
    Result.Values := TArray<string>.Create(ACases[0].Area + '/**');
    Result.Applicable := True;
    Result.Text := cTexts[TPatternText.SuggestExclude].Fmt([Result.Values[0]]);
  end;
end;

function CompareCases(const ALeft, ARight: TSuppressionCase): Integer;
begin
  Result := CompareText(ALeft.Path, ARight.Path);
  if Result = 0 then
  begin
    Result := ALeft.Line - ARight.Line;
  end;
end;

function CompareGroups(const ALeft, ARight: TPatternGroup): Integer;
begin
  Result := ARight.Count - ALeft.Count;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Key, ARight.Key);
  end;
end;

/// <summary>Gruppe aus ACases (nach Pfad und Zeile sortiert) für einen Durchgang.</summary>
function BuildGroup(const ARule, AKey: string; APass: TPass; const ACases: TArray<TSuppressionCase>;
  const ALookup: TPatternOptionLookup): TPatternGroup;
var
  mCase: TSuppressionCase;
  mThread: Boolean;
  mReasons: TList<string>;
  I: Integer;
begin
  Result := Default(TPatternGroup);
  Result.Key := AKey;
  Result.Count := Length(ACases);
  mThread := True;
  mReasons := TList<string>.Create;
  try
    for mCase in ACases do
    begin
      if mCase.Source = TPatternSource.Suppression then
      begin
        Inc(Result.Suppressions);
      end
      else
      begin
        Inc(Result.Baselined);
      end;
      if mCase.Features.Context <> 'thread-execute' then
      begin
        mThread := False;
      end;
      if mCase.Features.Reason <> '' then
      begin
        mReasons.Add(mCase.Features.Reason);
      end;
    end;
    // Beispiele: die ersten Stellen nach Pfad und Zeile.
    SetLength(Result.Examples, Min(cPatternExamples, Length(ACases)));
    for I := 0 to High(Result.Examples) do
    begin
      Result.Examples[I].Path := ACases[I].Path;
      Result.Examples[I].Line := ACases[I].Line;
    end;
    Result.Title := GroupTitle(APass, ACases[0], mThread, CommonWords(mReasons.ToArray, Length(ACases)));
    Result.Suggestion := Suggestion(ARule, APass, ACases, mThread, ALookup);
  finally
    mReasons.Free;
  end;
end;

{ TSuppressionPatterns }

constructor TSuppressionPatterns.Create(AMinSize: Integer);
begin
  inherited Create;
  FCases := TList<TSuppressionCase>.Create;
  FMinSize := AMinSize;
  if FMinSize < 1 then
  begin
    FMinSize := cDefaultMinPatternSize;
  end;
end;

destructor TSuppressionPatterns.Destroy;
begin
  FCases.Free;
  inherited;
end;

procedure TSuppressionPatterns.AddCase(const ARule, APath: string; ASource: TPatternSource; ALine: Integer;
  const AFeatures: TSuppressionFeatures);
var
  mCase: TSuppressionCase;
begin
  mCase := Default(TSuppressionCase);
  // Eine frühere Kennung gehört zur heutigen Regel.
  mCase.Rule := LowerCase(TRuleIdAliases.Current(ARule));
  mCase.Source := ASource;
  mCase.Path := StringReplace(APath, '\', '/', [rfReplaceAll]);
  mCase.Line := ALine;
  mCase.Features := AFeatures;
  mCase.Area := TSuppressionFeatureReader.AreaOf(mCase.Path);
  FCases.Add(mCase);
end;

/// <summary>Text des Kommentars, der bei APosition beginnt.</summary>
function CommentAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): string;
var
  mToken: TPascalToken;
begin
  Result := '';
  for mToken in ATokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Comment) and (mToken.StartPos.Line = APosition.Line) and
      (mToken.StartPos.Character = APosition.Character) then
    begin
      Exit(mToken.Text);
    end;
  end;
end;

procedure TSuppressionPatterns.AddSuppressions(const APath, AText: string);
var
  mTree: TSyntaxTree;
  mSuppressions: TSuppressions;
  mEntry: TSuppressionEntry;
  mFeatures: TSuppressionFeatures;
  mReason, mId: string;
begin
  Inc(FFiles);
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    mSuppressions := TSuppressions.Create(mTree.Tokens);
    try
      for mEntry in mSuppressions.Entries do
      begin
        mReason := TSuppressionFeatureReader.ReasonOf(CommentAt(mTree.Tokens, mEntry.Range.StartPos));
        if mEntry.TargetLine >= 0 then
        begin
          mFeatures := TSuppressionFeatureReader.Extract(AText, mTree, mEntry.TargetLine, mReason);
        end
        else
        begin
          mFeatures := Default(TSuppressionFeatures);
          mFeatures.Reason := TSuppressionFeatureReader.NormalizeReason(mReason);
        end;
        for mId in mEntry.Ids do
        begin
          AddCase(mId, APath, TPatternSource.Suppression, mEntry.TargetLine, mFeatures);
        end;
      end;
    finally
      mSuppressions.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TSuppressionPatterns.AddBaselined(const APath, AText: string; const AMarks: TArray<TBaselineMark>);
var
  mTree: TSyntaxTree;
  mMark: TBaselineMark;
begin
  if Length(AMarks) = 0 then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    for mMark in AMarks do
    begin
      if mMark.State = TBaselineState.Unchanged then
      begin
        AddCase(mMark.Finding.RuleId, APath, TPatternSource.Baseline, mMark.Finding.Range.StartPos.Line,
          TSuppressionFeatureReader.Extract(AText, mTree, mMark.Finding.Range.StartPos.Line, ''));
      end;
    end;
  finally
    mTree.Free;
  end;
end;

type
  TCaseBuckets = TObjectDictionary<string, TList<TSuppressionCase>>;

/// <summary>Sortiert ACases nach dem Schlüssel des Durchgangs APass; Fälle ohne Schlüssel kommen nicht hinein.
/// </summary>
function BucketCases(APass: TPass; const ACases: TList<TSuppressionCase>): TCaseBuckets;
var
  mCase: TSuppressionCase;
  mKey: TFeatureKey;
  mBucket: TList<TSuppressionCase>;
begin
  Result := TCaseBuckets.Create([doOwnsValues]);
  for mCase in ACases do
  begin
    mKey := PassKey(APass, mCase);
    if not mKey.Valid then
    begin
      Continue;
    end;
    if not Result.TryGetValue(mKey.Key, mBucket) then
    begin
      mBucket := TList<TSuppressionCase>.Create;
      Result.Add(mKey.Key, mBucket);
    end;
    mBucket.Add(mCase);
  end;
end;

/// <summary>Nimmt die Fälle aus ARemaining, deren Schlüssel in ATaken steht.</summary>
procedure DropTaken(APass: TPass; const ATaken: TList<string>; ARemaining: TList<TSuppressionCase>);
var
  mKept: TList<TSuppressionCase>;
  mCase: TSuppressionCase;
  mKey: TFeatureKey;
begin
  mKept := TList<TSuppressionCase>.Create;
  try
    for mCase in ARemaining do
    begin
      mKey := PassKey(APass, mCase);
      if not (mKey.Valid and ATaken.Contains(mKey.Key)) then
      begin
        mKept.Add(mCase);
      end;
    end;
    ARemaining.Clear;
    ARemaining.AddRange(mKept);
  finally
    mKept.Free;
  end;
end;

/// <summary>Ein Durchgang: Gruppen ab AMinSize aus den Fällen, die noch in keiner Gruppe sind.</summary>
procedure GroupPass(const ARule: string; APass: TPass; AMinSize: Integer; const ALookup: TPatternOptionLookup;
  ARemaining: TList<TSuppressionCase>; AGroups: TList<TPatternGroup>);
var
  mBuckets: TCaseBuckets;
  mPair: TPair<string, TList<TSuppressionCase>>;
  mTaken: TList<string>;
begin
  mBuckets := BucketCases(APass, ARemaining);
  mTaken := TList<string>.Create;
  try
    for mPair in mBuckets do
    begin
      if mPair.Value.Count < AMinSize then
      begin
        Continue;
      end;
      mPair.Value.Sort(TComparer<TSuppressionCase>.Construct(CompareCases));
      AGroups.Add(BuildGroup(ARule, mPair.Key, APass, mPair.Value.ToArray, ALookup));
      mTaken.Add(mPair.Key);
    end;
    DropTaken(APass, mTaken, ARemaining);
  finally
    mTaken.Free;
    mBuckets.Free;
  end;
end;

/// <summary>Teilt ACases (einer Regel) in Gruppen ab AMinSize; der Rest bleibt in ARest.</summary>
function GroupRule(const ARule: string; const ACases: TList<TSuppressionCase>; AMinSize: Integer;
  const ALookup: TPatternOptionLookup; out ARest: Integer): TArray<TPatternGroup>;
var
  mRemaining: TList<TSuppressionCase>;
  mGroups: TList<TPatternGroup>;
  mPass: TPass;
begin
  mRemaining := TList<TSuppressionCase>.Create(ACases);
  mGroups := TList<TPatternGroup>.Create(TComparer<TPatternGroup>.Construct(CompareGroups));
  try
    for mPass in cPasses do
    begin
      GroupPass(ARule, mPass, AMinSize, ALookup, mRemaining, mGroups);
    end;
    mGroups.Sort;
    ARest := mRemaining.Count;
    Result := mGroups.ToArray;
  finally
    mGroups.Free;
    mRemaining.Free;
  end;
end;

function TSuppressionPatterns.Report(const ALookup: TPatternOptionLookup): TArray<TRulePatterns>;
var
  mByRule: TObjectDictionary<string, TList<TSuppressionCase>>;
  mCase: TSuppressionCase;
  mList: TList<TSuppressionCase>;
  mPair: TPair<string, TList<TSuppressionCase>>;
  mResult: TList<TRulePatterns>;
  mRule: TRulePatterns;
begin
  mByRule := TObjectDictionary<string, TList<TSuppressionCase>>.Create([doOwnsValues]);
  mResult := TList<TRulePatterns>.Create(TComparer<TRulePatterns>.Construct(
    function(const ALeft, ARight: TRulePatterns): Integer
    begin
      Result := ARight.Total - ALeft.Total;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Rule, ARight.Rule);
      end;
    end));
  try
    for mCase in FCases do
    begin
      if not mByRule.TryGetValue(mCase.Rule, mList) then
      begin
        mList := TList<TSuppressionCase>.Create;
        mByRule.Add(mCase.Rule, mList);
      end;
      mList.Add(mCase);
    end;
    for mPair in mByRule do
    begin
      if mPair.Value.Count < FMinSize then
      begin
        Continue;
      end;
      mRule := Default(TRulePatterns);
      mRule.Rule := mPair.Key;
      mRule.Total := mPair.Value.Count;
      for mCase in mPair.Value do
      begin
        if mCase.Source = TPatternSource.Suppression then
        begin
          Inc(mRule.Suppressions);
        end
        else
        begin
          Inc(mRule.Baselined);
        end;
      end;
      mRule.Groups := GroupRule(mPair.Key, mPair.Value, FMinSize, ALookup, mRule.Rest);
      mResult.Add(mRule);
    end;
    mResult.Sort;
    Result := mResult.ToArray;
  finally
    mResult.Free;
    mByRule.Free;
  end;
end;

function SuggestionKindName(AKind: TPatternSuggestionKind): string;
begin
  case AKind of
    TPatternSuggestionKind.Option:
      Result := 'option';
    TPatternSuggestionKind.Exclude:
      Result := 'exclude';
    TPatternSuggestionKind.NewOption:
      Result := 'newOption';
    TPatternSuggestionKind.ReportFalseAlarm:
      Result := 'reportFalseAlarm';
  else
    Result := 'none';
  end;
end;

procedure RenderTextRule(ABuilder: TStringBuilder; const ARule: TRulePatterns);
var
  mGroup: TPatternGroup;
  mExample: TPatternExample;
begin
  ABuilder.Append(cTexts[TPatternText.RuleHeader].Fmt([ARule.Rule, ARule.Suppressions, ARule.Baselined]))
    .Append(sLineBreak);
  for mGroup in ARule.Groups do
  begin
    ABuilder.Append(cTexts[TPatternText.GroupLine].Fmt([mGroup.Count, mGroup.Title])).Append(sLineBreak);
    ABuilder.Append('        ').Append(mGroup.Suggestion.Text).Append(sLineBreak);
    for mExample in mGroup.Examples do
    begin
      ABuilder.Append(cTexts[TPatternText.Example].Fmt([mExample.Path, mExample.Line + 1])).Append(sLineBreak);
    end;
  end;
  if ARule.Rest > 0 then
  begin
    ABuilder.Append(cTexts[TPatternText.Rest].Fmt([ARule.Rest])).Append(sLineBreak);
  end;
end;

procedure RenderJsonGroup(ABuilder: TStringBuilder; const AGroup: TPatternGroup);
var
  I: Integer;
begin
  ABuilder.Append('{"key":').Append(TFindingsOutput.JsonString(AGroup.Key));
  ABuilder.Append(',"title":').Append(TFindingsOutput.JsonString(AGroup.Title));
  ABuilder.Append(Format(',"count":%d,"suppressions":%d,"baselined":%d,"examples":[',
    [AGroup.Count, AGroup.Suppressions, AGroup.Baselined]));
  for I := 0 to High(AGroup.Examples) do
  begin
    if I > 0 then
    begin
      ABuilder.Append(',');
    end;
    ABuilder.Append('{"path":').Append(TFindingsOutput.JsonString(AGroup.Examples[I].Path));
    ABuilder.Append(Format(',"line":%d}', [AGroup.Examples[I].Line + 1]));
  end;
  ABuilder.Append('],"suggestion":{"kind":')
    .Append(TFindingsOutput.JsonString(SuggestionKindName(AGroup.Suggestion.Kind)));
  ABuilder.Append(',"option":').Append(TFindingsOutput.JsonString(AGroup.Suggestion.Option));
  ABuilder.Append(',"default":').Append(TFindingsOutput.JsonString(AGroup.Suggestion.DefaultJson));
  ABuilder.Append(',"values":[');
  for I := 0 to High(AGroup.Suggestion.Values) do
  begin
    if I > 0 then
    begin
      ABuilder.Append(',');
    end;
    ABuilder.Append(TFindingsOutput.JsonString(AGroup.Suggestion.Values[I]));
  end;
  ABuilder.Append('],"applicable":');
  if AGroup.Suggestion.Applicable then
  begin
    ABuilder.Append('true');
  end
  else
  begin
    ABuilder.Append('false');
  end;
  ABuilder.Append(',"text":').Append(TFindingsOutput.JsonString(AGroup.Suggestion.Text)).Append('}}');
end;

procedure RenderJsonRule(ABuilder: TStringBuilder; const ARule: TRulePatterns);
var
  I: Integer;
begin
  ABuilder.Append('{"rule":').Append(TFindingsOutput.JsonString(ARule.Rule));
  ABuilder.Append(Format(',"total":%d,"suppressions":%d,"baselined":%d,"rest":%d,"groups":[',
    [ARule.Total, ARule.Suppressions, ARule.Baselined, ARule.Rest]));
  for I := 0 to High(ARule.Groups) do
  begin
    if I > 0 then
    begin
      ABuilder.Append(',');
    end;
    RenderJsonGroup(ABuilder, ARule.Groups[I]);
  end;
  ABuilder.Append(']}');
end;

function TSuppressionPatterns.Render(AFormat: TFindingsFormat; const ALookup: TPatternOptionLookup): string;
var
  mBuilder: TStringBuilder;
  mRules: TArray<TRulePatterns>;
  I: Integer;
begin
  mRules := Report(ALookup);
  mBuilder := TStringBuilder.Create;
  try
    if AFormat = TFindingsFormat.Text then
    begin
      for I := 0 to High(mRules) do
      begin
        RenderTextRule(mBuilder, mRules[I]);
        mBuilder.Append(sLineBreak);
      end;
      mBuilder.Append(cTexts[TPatternText.SummaryLine].Fmt([FFiles, Length(mRules)])).Append(sLineBreak);
    end
    else
    begin
      mBuilder.Append('{"patterns":[');
      for I := 0 to High(mRules) do
      begin
        if I > 0 then
        begin
          mBuilder.Append(',');
        end;
        RenderJsonRule(mBuilder, mRules[I]);
      end;
      mBuilder.Append(Format('],"files":%d,"minSize":%d}', [FFiles, FMinSize]));
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Findings.SuppressionPatterns', cTexts);

end.
