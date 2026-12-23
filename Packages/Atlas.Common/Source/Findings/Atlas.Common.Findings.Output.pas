/// <summary>Ausgabe des Kommandozeilen-Linters als Text, JSON oder SARIF 2.1.0 und Exit-Code nach --fail-on.</summary>
/// <remarks>
/// Ausgabe des Kommandozeilen-Linters als Text, JSON oder SARIF 2.1.0 und
/// Exit-Code nach --fail-on. Die CI-Formate github, gitlab, checkstyle und junit
/// (#1432, #1433) stehen in Atlas.Common.Findings.Output.Ci. Positionen in Text und SARIF beginnen bei 1, im
/// JSON wie im LSP bei 0.
///
/// SARIF für GitHub Code Scanning: Pfade relativ zur Quellwurzel mit
/// uriBaseId "%SRCROOT%" (die Wurzel steht in run.originalUriBaseIds),
/// Dateien außerhalb als absoluter file:-URI. message.text ist der englische
/// Katalogname der Regel ohne Konfidenz-Zusatz; die Konfidenz steht in
/// properties.confidence, die deutsche Meldung des Treffers in properties.detail.
/// Im JSON steht die Konfidenz ebenso in properties.confidence und zusätzlich
/// als "confidence" neben "severity" (älteres Feld, bleibt erhalten). Eine nicht lesbare Datei trägt im JSON "error".
///
/// Regeln für SARIF kommen als TFindingRuleInfo (englische Katalogtexte) vom Aufrufer: Die Ausgabe kennt die
/// Prüfregeln nicht.
///
/// Baseline (#97): Trägt TCheckedFile.Marks die Treffer mit Fingerabdrücken,
/// bekommt jedes Ergebnis partialFingerprints mit dem Baseline-Fingerabdruck
/// ("atlasBaseline/v1": Regel, Routine und Zeile) und dem Kontext
/// ("atlasContext/v1"), je mit ":n" für den n-ten gleichen Treffer der Datei.
/// So erkennt Code Scanning verschobene Treffer wieder. Mit Baseline steht
/// zusätzlich baselineState "new", "unchanged" oder "absent" am Ergebnis;
/// unveränderte Treffer tragen eine externe Unterdrückung (suppressions, kind
/// "external"), nicht mehr gefundene stehen ohne Region mit der Datei da. Text,
/// JSON und der Exit-Code sehen weiter nur die neuen Treffer (Findings).</remarks>
unit Atlas.Common.Findings.Output;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Baseline;

type
  /// <summary>Treffer einer geprüften Datei.</summary>
  TCheckedFile = record
    /// <summary>Pfad relativ zum Ordner der Konfiguration, mit "\" oder "/".</summary>
    Path: string;
    /// <summary>Vollständiger Pfad für SARIF (#95); '' = unbekannt, dann gilt Path.</summary>
    FullPath: string;
    Findings: TArray<TRuleFinding>;
    /// <summary>Grund, warum die Datei nicht lesbar war und ungeprüft blieb; '' = geprüft.</summary>
    Error: string;
    /// <summary>Für SARIF (#97): alle Treffer mit Fingerabdrücken und Zustand gegenüber der Baseline, samt der
    /// unveränderten und nicht mehr gefundenen. Leer = SARIF nimmt Findings ohne Fingerabdrücke.</summary>
    Marks: TArray<TBaselineMark>;
  end;

  /// <summary>Github: Workflow-Befehle (#1432); Gitlab: Code Quality, Checkstyle und Junit: XML (#1433).</summary>
  TFindingsFormat = (Text, Json, Sarif, Github, Gitlab, Checkstyle, Junit);

  /// <summary>Ab welchem Schweregrad der Linter mit Exit-Code 1 endet (--fail-on).</summary>
  TFailOn = (Error, Warning, Never);

  /// <summary>Prüft, ob es eine Datei oder einen Ordner gibt.</summary>
  TPathExists = reference to function(const APath: string): Boolean;

  TFindingsOutput = class
  public const
    cExitClean = TFindingsExitCodes.cClean;
    /// <summary>Mindestens ein Treffer ab dem Schweregrad aus --fail-on.</summary>
    cExitFindings = TFindingsExitCodes.cFindings;
    /// <summary>Aufruf- oder Lesefehler, vergibt der Aufrufer.</summary>
    cExitFailure = TFindingsExitCodes.cFailure;
    cSourceRootId = '%SRCROOT%';
  public
    /// <summary>Name der Art eines Schritts (#2574) in JSON, SARIF und data.atlasPath.</summary>
    class function StepKindName(AKind: TRuleStepKind): string; static;
    /// <summary>Format aus dem Text von --format (text, json, sarif, github, gitlab, checkstyle, junit; ohne
    /// Groß-/Kleinschreibung und Leerraum am Rand); False bei anderem Text.</summary>
    class function TryParseFormat(const AText: string; out AFormat: TFindingsFormat): Boolean; static;
    /// <summary>Schwelle aus dem Text von --fail-on (error, warning, never; ohne Groß-/Kleinschreibung); False und
    /// Error bei anderem Text.</summary>
    class function TryParseFailOn(const AText: string; out AFailOn: TFailOn): Boolean; static;
    /// <summary>Format nur für Treffer (SARIF und die CI-Formate): nicht für Metriken, TODOs, Baseline-Bericht und
    /// Formatierung, die nur Text und JSON kennen.</summary>
    class function FindingsOnly(AFormat: TFindingsFormat): Boolean; static;
    /// <summary>Braucht AFormat TCheckedFile.Marks mit Fingerabdrücken (SARIF, GitLab)?</summary>
    class function NeedsMarks(AFormat: TFindingsFormat): Boolean; static;
    /// <summary>ARules: die Regeln des Laufs für SARIF mit englischen Katalogtexten (Name '' = ohne
    /// Katalogeintrag, dann gilt Description); ASourceRoot: Quellwurzel für SARIF; '' = Pfade aus TCheckedFile.Path
    /// ohne uriBaseId.</summary>
    class function Render(const AFiles: TArray<TCheckedFile>; AFormat: TFindingsFormat;
      const ARules: TArray<TFindingRuleInfo>; const ASourceRoot: string): string; overload; static;
    /// <summary>Wie oben ohne Quellwurzel (ASourceRoot = '').</summary>
    class function Render(const AFiles: TArray<TCheckedFile>; AFormat: TFindingsFormat;
      const ARules: TArray<TFindingRuleInfo>): string; overload; static;
    /// <summary>Format Json mit "indexUnits": so viele Units standen beim Prüfen im Symbolindex. 0 = kein Projekt
    /// gefunden; Regeln, die den Index brauchen, melden dann nichts, und wer die Ausgabe auswertet, hielte das sonst
    /// für "keine Treffer". Ohne Index (--no-index) gilt Render, das Feld fehlt.</summary>
    class function JsonWithIndex(const AFiles: TArray<TCheckedFile>; AIndexUnits: Integer): string; static;
    /// <summary>1, wenn ein Treffer AFailOn erreicht (Standard: ein Fehler), sonst 0.</summary>
    class function ExitCode(const AFiles: TArray<TCheckedFile>; AFailOn: TFailOn): Integer; overload; static;
    /// <summary>Wie oben mit AFailOn = Error.</summary>
    class function ExitCode(const AFiles: TArray<TCheckedFile>): Integer; overload; static;
    /// <summary>Nächster Ordner ab AStart aufwärts, der ".git" enthält; '' ohne.</summary>
    class function FindGitRoot(const AStart: string; const AExists: TPathExists): string; static;
    /// <summary>
    ///   URI für SARIF: relativ zu ASourceRoot (ARelative = True) oder, außerhalb
    ///   der Wurzel, absolut als file:-URI. Prozent-kodiert wie RFC 3986.
    /// </summary>
    class function SarifUri(const AFullPath, ASourceRoot: string; out ARelative: Boolean): string; static;
    /// <summary>file-URI zu einem vollen Pfad für SARIF, kodiert; UNC-Pfade werden zu file://server/….</summary>
    class function FileUri(const AFullPath: string): string; static;
    /// <summary>Kennung des Schweregrads für Ausgaben: "error", "warning", "info" oder "hint".</summary>
    class function SeverityName(ASeverity: TRuleSeverity): string; static;
    /// <summary>Konfidenz als Wort in der Sprache der Texte: "hoch", "mittel", "niedrig" bzw. "high", "medium", "low";
    /// für Maschinen gilt ConfidenceName.</summary>
    class function ConfidenceText(AConfidence: TRuleConfidence): string; static;
    /// <summary>AText als JSON-Zeichenkette mit Anführungszeichen und Maskierung.</summary>
    class function JsonString(const AText: string): string; static;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Product.Version,
  Atlas.Text.Json,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TOutputText = (FindingLine, Summary);

const
  cTexts: array[TOutputText] of TAtlasText = (
    (De: '%s(%d,%d): %s %s [Konfidenz %s]: %s'; En: '%s(%d,%d): %s %s [confidence %s]: %s'),
    (De: '%d Treffer in %d von %d Dateien'; En: '%d findings in %d of %d files'));
  /// <summary>Wörter der Konfidenz in beiden Sprachen.</summary>
  cConfidences: array[TRuleConfidence] of TAtlasText = (
    (De: 'niedrig'; En: 'low'),
    (De: 'mittel'; En: 'medium'),
    (De: 'hoch'; En: 'high'));

{$SCOPEDENUMS OFF}

{ TFindingsOutput }

class function TFindingsOutput.StepKindName(AKind: TRuleStepKind): string;
begin
  case AKind of
    TRuleStepKind.Condition:
      Result := 'condition';
    TRuleStepKind.Freeing:
      Result := 'freeing';
    TRuleStepKind.Loop:
      Result := 'loop';
    TRuleStepKind.Assignment:
      Result := 'assignment';
  else
    Result := 'access';
  end;
end;

class function TFindingsOutput.TryParseFormat(const AText: string; out AFormat: TFindingsFormat): Boolean;
var
  mValue: string;
begin
  mValue := LowerCase(Trim(AText));
  Result := True;
  if mValue = 'text' then
  begin
    AFormat := TFindingsFormat.Text;
  end
  else if mValue = 'json' then
  begin
    AFormat := TFindingsFormat.Json;
  end
  else if mValue = 'sarif' then
  begin
    AFormat := TFindingsFormat.Sarif;
  end
  else if mValue = 'github' then
  begin
    AFormat := TFindingsFormat.Github;
  end
  else if mValue = 'gitlab' then
  begin
    AFormat := TFindingsFormat.Gitlab;
  end
  else if mValue = 'checkstyle' then
  begin
    AFormat := TFindingsFormat.Checkstyle;
  end
  else if mValue = 'junit' then
  begin
    AFormat := TFindingsFormat.Junit;
  end
  else
  begin
    AFormat := TFindingsFormat.Text;
    Result := False;
  end;
end;

class function TFindingsOutput.TryParseFailOn(const AText: string; out AFailOn: TFailOn): Boolean;
var
  mValue: string;
begin
  mValue := LowerCase(Trim(AText));
  Result := True;
  if mValue = 'error' then
  begin
    AFailOn := TFailOn.Error;
  end
  else if mValue = 'warning' then
  begin
    AFailOn := TFailOn.Warning;
  end
  else if mValue = 'never' then
  begin
    AFailOn := TFailOn.Never;
  end
  else
  begin
    AFailOn := TFailOn.Error;
    Result := False;
  end;
end;

class function TFindingsOutput.FindingsOnly(AFormat: TFindingsFormat): Boolean;
begin
  Result := not (AFormat in [TFindingsFormat.Text, TFindingsFormat.Json]);
end;

class function TFindingsOutput.NeedsMarks(AFormat: TFindingsFormat): Boolean;
begin
  Result := AFormat in [TFindingsFormat.Sarif, TFindingsFormat.Gitlab];
end;

function SarifLevel(ASeverity: TRuleSeverity): string;
begin
  case ASeverity of
    TRuleSeverity.Error:
      Result := 'error';
    TRuleSeverity.Warning:
      Result := 'warning';
  else
    Result := 'note';
  end;
end;

class function TFindingsOutput.Render(const AFiles: TArray<TCheckedFile>; AFormat: TFindingsFormat;
  const ARules: TArray<TFindingRuleInfo>): string;
begin
  Result := Render(AFiles, AFormat, ARules, '');
end;

class function TFindingsOutput.ExitCode(const AFiles: TArray<TCheckedFile>; AFailOn: TFailOn): Integer;
var
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
begin
  Result := cExitClean;
  if AFailOn = TFailOn.Never then
  begin
    Exit;
  end;
  // Treffer aus der Baseline sind hier schon ausgeblendet und zählen deshalb nie.
  for mCheckedFile in AFiles do
  begin
    for mFinding in mCheckedFile.Findings do
    begin
      if (mFinding.Severity = TRuleSeverity.Error) or
        ((AFailOn = TFailOn.Warning) and (mFinding.Severity = TRuleSeverity.Warning)) then
      begin
        Exit(cExitFindings);
      end;
    end;
  end;
end;

function UriPath(const APath: string): string;
begin
  Result := StringReplace(APath, '\', '/', [rfReplaceAll]);
end;

/// <summary>Prozent-Kodierung nach RFC 3986; "/" und ":" (Laufwerk) bleiben.</summary>
function EncodeUri(const APath: string): string;
var
  mBytes: TBytes;
  B: Byte;
begin
  Result := '';
  mBytes := TEncoding.UTF8.GetBytes(APath);
  for B in mBytes do
  begin
    if (B in [Ord('A')..Ord('Z'), Ord('a')..Ord('z'), Ord('0')..Ord('9')]) or
      (B in [Ord('-'), Ord('.'), Ord('_'), Ord('~'), Ord('/'), Ord(':')]) then
    begin
      Result := Result + Chr(B);
    end
    else
    begin
      Result := Result + '%' + IntToHex(B, 2);
    end;
  end;
end;

class function TFindingsOutput.ExitCode(const AFiles: TArray<TCheckedFile>): Integer;
begin
  Result := ExitCode(AFiles, TFailOn.Error);
end;

class function TFindingsOutput.FindGitRoot(const AStart: string; const AExists: TPathExists): string;
var
  mDir, mParent: string;
begin
  mDir := ExcludeTrailingPathDelimiter(AStart);
  while mDir <> '' do
  begin
    if AExists(IncludeTrailingPathDelimiter(mDir) + '.git') then
    begin
      Exit(mDir);
    end;
    mParent := ExtractFileDir(mDir);
    if (mParent = mDir) or (mParent = '') then
    begin
      Break;
    end;
    mDir := mParent;
  end;
  Result := '';
end;

class function TFindingsOutput.SarifUri(const AFullPath, ASourceRoot: string; out ARelative: Boolean): string;
var
  mPath, mRoot: string;
begin
  mPath := UriPath(AFullPath);
  mRoot := UriPath(ASourceRoot);
  if (mRoot <> '') and (mRoot[Length(mRoot)] <> '/') then
  begin
    mRoot := mRoot + '/';
  end;
  // Windows-Pfade unterscheiden keine Groß- und Kleinschreibung.
  ARelative := (mRoot <> '') and (Length(mPath) > Length(mRoot)) and SameText(Copy(mPath, 1, Length(mRoot)), mRoot);
  if ARelative then
  begin
    Result := EncodeUri(Copy(mPath, Length(mRoot) + 1, MaxInt));
  end
  else
  begin
    Result := FileUri(AFullPath);
  end;
end;

function RenderText(const AFiles: TArray<TCheckedFile>): string;
var
  mBuilder: TStringBuilder;
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mCount, mFilesWithFindings: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mCount := 0;
    mFilesWithFindings := 0;
    for mCheckedFile in AFiles do
    begin
      if Length(mCheckedFile.Findings) > 0 then
      begin
        Inc(mFilesWithFindings);
      end;
      for mFinding in mCheckedFile.Findings do
      begin
        Inc(mCount);
        // Konfidenz als eigene Spalte vor der Meldung, nicht im Meldungstext (#144).
        mBuilder.Append(cTexts[TOutputText.FindingLine].Fmt([mCheckedFile.Path,
          mFinding.Range.StartPos.Line + 1, mFinding.Range.StartPos.Character + 1,
          TFindingsOutput.SeverityName(mFinding.Severity), mFinding.RuleId,
          TFindingsOutput.ConfidenceText(mFinding.Confidence),
          mFinding.Message]));
        mBuilder.Append(sLineBreak);
      end;
    end;
    mBuilder.Append(cTexts[TOutputText.Summary].Fmt([mCount, mFilesWithFindings, Length(AFiles)]));
    mBuilder.Append(sLineBreak);
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

function JsonPosition(const APos: TTextPosition): string;
begin
  Result := Format('{"line":%d,"character":%d}', [APos.Line, APos.Character]);
end;

function JsonRange(const ARange: TTextRange): string;
begin
  Result := '{"start":' + JsonPosition(ARange.StartPos) + ',"end":' + JsonPosition(ARange.EndPos) + '}';
end;

/// <summary>Weitere Stellen eines Treffers (#2569) als ,"related":[…]; '' ohne. Eine Stelle ohne Dateinamen liegt
/// in der geprüften Datei APath.</summary>
function JsonRelated(const AFinding: TRuleFinding; const APath: string): string;
var
  mRelated: TRuleRelated;
  mFile: string;
begin
  Result := '';
  for mRelated in AFinding.Related do
  begin
    mFile := mRelated.FileName;
    if mFile = '' then
    begin
      mFile := APath;
    end;
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + '{"path":' + TFindingsOutput.JsonString(UriPath(mFile)) + ',"message":' +
      TFindingsOutput.JsonString(mRelated.Message) + ',"range":' + JsonRange(mRelated.Range) + '}';
  end;
  if Result <> '' then
  begin
    Result := ',"related":[' + Result + ']';
  end;
end;

/// <summary>Weg zum Befund (#2574) als ,"path":[…] mit Nummer, Art, Datei, Beschriftung und Bereich je Schritt; ''
/// ohne. Ein Schritt ohne Dateinamen liegt in der geprüften Datei APath.</summary>
function JsonPath(const AFinding: TRuleFinding; const APath: string): string;
var
  mIndex: Integer;
  mFile: string;
begin
  Result := '';
  for mIndex := 0 to High(AFinding.Path) do
  begin
    mFile := AFinding.Path[mIndex].FileName;
    if mFile = '' then
    begin
      mFile := APath;
    end;
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + '{"step":' + IntToStr(mIndex + 1) + ',"kind":' +
      TFindingsOutput.JsonString(TFindingsOutput.StepKindName(AFinding.Path[mIndex].Kind)) + ',"path":' +
      TFindingsOutput.JsonString(UriPath(mFile)) + ',"message":' +
      TFindingsOutput.JsonString(AFinding.Path[mIndex].Message) + ',"range":' +
      JsonRange(AFinding.Path[mIndex].Range) + '}';
  end;
  if Result <> '' then
  begin
    Result := ',"path":[' + Result + ']';
  end;
end;

function RenderJson(const AFiles: TArray<TCheckedFile>): string;
var
  mBuilder: TStringBuilder;
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mFirstFile, mFirstFinding: Boolean;
  mCounts: array[TRuleSeverity] of Integer;
  mSeverity: TRuleSeverity;
begin
  for mSeverity := Low(TRuleSeverity) to High(TRuleSeverity) do
  begin
    mCounts[mSeverity] := 0;
  end;
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('{"files":[');
    mFirstFile := True;
    for mCheckedFile in AFiles do
    begin
      if not mFirstFile then
      begin
        mBuilder.Append(',');
      end;
      mFirstFile := False;
      mBuilder.Append('{"path":').Append(TFindingsOutput.JsonString(UriPath(mCheckedFile.Path)));
      if mCheckedFile.Error <> '' then
      begin
        mBuilder.Append(',"error":').Append(TFindingsOutput.JsonString(mCheckedFile.Error));
      end;
      mBuilder.Append(',"findings":[');
      mFirstFinding := True;
      for mFinding in mCheckedFile.Findings do
      begin
        Inc(mCounts[mFinding.Severity]);
        if not mFirstFinding then
        begin
          mBuilder.Append(',');
        end;
        mFirstFinding := False;
        mBuilder.Append('{"rule":').Append(TFindingsOutput.JsonString(mFinding.RuleId));
        mBuilder.Append(',"severity":').Append(TFindingsOutput.JsonString(TFindingsOutput.SeverityName(mFinding.Severity)));
        mBuilder.Append(',"confidence":').Append(TFindingsOutput.JsonString(ConfidenceName(mFinding.Confidence)));
        mBuilder.Append(',"message":').Append(TFindingsOutput.JsonString(mFinding.Message));
        mBuilder.Append(',"range":{"start":').Append(JsonPosition(mFinding.Range.StartPos));
        mBuilder.Append(',"end":').Append(JsonPosition(mFinding.Range.EndPos)).Append('}');
        mBuilder.Append(JsonRelated(mFinding, mCheckedFile.Path));
        mBuilder.Append(JsonPath(mFinding, mCheckedFile.Path));
        // Wie in SARIF unter properties (#144); "confidence" oben bleibt für bestehende Auswertungen.
        mBuilder.Append(',"properties":{"confidence":').Append(
          TFindingsOutput.JsonString(ConfidenceName(mFinding.Confidence))).Append('}}');
      end;
      mBuilder.Append(']}');
    end;
    mBuilder.Append(Format('],"summary":{"files":%d,"errors":%d,"warnings":%d,"information":%d,"hints":%d}}',
      [Length(AFiles), mCounts[TRuleSeverity.Error], mCounts[TRuleSeverity.Warning],
      mCounts[TRuleSeverity.Information], mCounts[TRuleSeverity.Hint]]));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>artifactLocation ohne die schließende Klammer.</summary>
function SarifLocation(const ACheckedFile: TCheckedFile; const ASourceRoot: string): string;
var
  mRelative: Boolean;
  mUri: string;
begin
  if (ASourceRoot = '') or (ACheckedFile.FullPath = '') then
  begin
    mUri := EncodeUri(UriPath(ACheckedFile.Path));
    mRelative := ASourceRoot <> '';
  end
  else
  begin
    mUri := TFindingsOutput.SarifUri(ACheckedFile.FullPath, ASourceRoot, mRelative);
  end;
  Result := '{"uri":' + TFindingsOutput.JsonString(mUri);
  if mRelative then
  begin
    Result := Result + ',"uriBaseId":' + TFindingsOutput.JsonString(TFindingsOutput.cSourceRootId);
  end;
end;

function BaselineStateName(AState: TBaselineState): string;
begin
  case AState of
    TBaselineState.New:
      Result := 'new';
    TBaselineState.Unchanged:
      Result := 'unchanged';
    TBaselineState.Absent:
      Result := 'absent';
  else
    Result := '';
  end;
end;

/// <summary>AKey mit ":n" für das n-te Vorkommen in ACounts.</summary>
function Occurrence(ACounts: TDictionary<string, Integer>; const AKey: string): string;
var
  mCount: Integer;
begin
  if not ACounts.TryGetValue(AKey, mCount) then
  begin
    mCount := 0;
  end;
  Inc(mCount);
  ACounts.AddOrSetValue(AKey, mCount);
  Result := AKey + ':' + IntToStr(mCount);
end;

type
  /// <summary>Schreibt einen SARIF-Lauf: Regeln, Wurzel und Ergebnisse. Immer der englische Katalog: stabile Texte
  /// für GitHub Code Scanning.</summary>
  TSarifWriter = class
  private
    FBuilder: TStringBuilder;
    FRules: TArray<TFindingRuleInfo>;
    /// <summary>Regel je Kennung (ohne Groß-/Kleinschreibung) als Index in FRules.</summary>
    FRuleIndex: TDictionary<string, Integer>;
    FSourceRoot: string;
    FFirst: Boolean;
    FLineCounts: TDictionary<string, Integer>;
    FContextCounts: TDictionary<string, Integer>;
    procedure Separate;
    function TryFindRule(const ARuleId: string; out ARule: TFindingRuleInfo): Boolean;
    function DefaultSeverityOf(const ARuleId: string): TRuleSeverity;
    function MessageOf(const AFinding: TRuleFinding): string;
    procedure AppendRule(const ARule: TFindingRuleInfo);
    procedure AppendRegion(const ARange: TTextRange);
    procedure AppendRelated(const ACheckedFile: TCheckedFile; const AFinding: TRuleFinding);
    procedure AppendPath(const ACheckedFile: TCheckedFile; const AFinding: TRuleFinding);
    procedure AppendMark(const ACheckedFile: TCheckedFile; const AMark: TBaselineMark);
    procedure AppendFinding(const ACheckedFile: TCheckedFile; const AFinding: TRuleFinding);
    procedure AppendFile(const ACheckedFile: TCheckedFile);
  public
    constructor Create(const ARules: TArray<TFindingRuleInfo>; const ASourceRoot: string);
    destructor Destroy; override;
    function Render(const AFiles: TArray<TCheckedFile>): string;
  end;

{ TSarifWriter }

constructor TSarifWriter.Create(const ARules: TArray<TFindingRuleInfo>; const ASourceRoot: string);
var
  mIndex: Integer;
begin
  inherited Create;
  FRules := ARules;
  FSourceRoot := ASourceRoot;
  FRuleIndex := TDictionary<string, Integer>.Create(Length(ARules));
  for mIndex := 0 to High(ARules) do
  begin
    FRuleIndex.AddOrSetValue(LowerCase(ARules[mIndex].Id), mIndex);
  end;
  FBuilder := TStringBuilder.Create;
  FLineCounts := TDictionary<string, Integer>.Create;
  FContextCounts := TDictionary<string, Integer>.Create;
end;

destructor TSarifWriter.Destroy;
begin
  FContextCounts.Free;
  FLineCounts.Free;
  FBuilder.Free;
  FRuleIndex.Free;
  inherited;
end;

/// <summary>Komma vor jedem Element außer dem ersten einer Liste.</summary>
procedure TSarifWriter.Separate;
begin
  if not FFirst then
  begin
    FBuilder.Append(',');
  end;
  FFirst := False;
end;

function TSarifWriter.TryFindRule(const ARuleId: string; out ARule: TFindingRuleInfo): Boolean;
var
  mIndex: Integer;
begin
  Result := FRuleIndex.TryGetValue(LowerCase(ARuleId), mIndex);
  if Result then
  begin
    ARule := FRules[mIndex];
  end;
end;

/// <summary>Standard-Schweregrad der Regel ARuleId; Hinweis, wenn sie fehlt.</summary>
function TSarifWriter.DefaultSeverityOf(const ARuleId: string): TRuleSeverity;
var
  mRule: TFindingRuleInfo;
begin
  Result := TRuleSeverity.Hint;
  if TryFindRule(ARuleId, mRule) then
  begin
    Result := mRule.DefaultSeverity;
  end;
end;

/// <summary>Englischer Katalogname der Regel; ohne Katalogeintrag die Meldung ohne Konfidenz-Zusatz.</summary>
function TSarifWriter.MessageOf(const AFinding: TRuleFinding): string;
var
  mRule: TFindingRuleInfo;
begin
  Result := AFinding.Message;
  if TryFindRule(AFinding.RuleId, mRule) and (mRule.Name <> '') then
  begin
    Result := mRule.Name;
  end;
end;

procedure TSarifWriter.AppendRule(const ARule: TFindingRuleInfo);
begin
  Separate;
  FBuilder.Append('{"id":').Append(TFindingsOutput.JsonString(ARule.Id));
  if ARule.Name <> '' then
  begin
    FBuilder.Append(',"name":').Append(TFindingsOutput.JsonString(ARule.Name));
    FBuilder.Append(',"shortDescription":{"text":').Append(TFindingsOutput.JsonString(ARule.Name));
    FBuilder.Append('},"fullDescription":{"text":').Append(TFindingsOutput.JsonString(ARule.Description));
    FBuilder.Append('},"properties":{"tags":[').Append(TFindingsOutput.JsonString(ARule.Category));
    FBuilder.Append(']}');
  end
  else
  begin
    FBuilder.Append(',"shortDescription":{"text":').Append(TFindingsOutput.JsonString(ARule.Description)).Append('}');
  end;
  FBuilder.Append(',"helpUri":').Append(TFindingsOutput.JsonString(ARule.HelpUri));
  FBuilder.Append(',"defaultConfiguration":{"level":').Append(TFindingsOutput.JsonString(
    SarifLevel(ARule.DefaultSeverity)));
  FBuilder.Append('}}');
end;

procedure TSarifWriter.AppendRegion(const ARange: TTextRange);
begin
  FBuilder.Append(Format(',"region":{"startLine":%d,"startColumn":%d,"endLine":%d,"endColumn":%d}',
    [ARange.StartPos.Line + 1, ARange.StartPos.Character + 1, ARange.EndPos.Line + 1, ARange.EndPos.Character + 1]));
end;

/// <summary>Weitere Stellen eines Treffers (#2569) als relatedLocations; ohne Stellen nichts. Eine Stelle ohne
/// Dateinamen liegt in der geprüften Datei.</summary>
procedure TSarifWriter.AppendRelated(const ACheckedFile: TCheckedFile; const AFinding: TRuleFinding);
var
  mIndex: Integer;
  mFile: TCheckedFile;
begin
  if AFinding.Related = nil then
  begin
    Exit;
  end;
  FBuilder.Append(',"relatedLocations":[');
  for mIndex := 0 to High(AFinding.Related) do
  begin
    if mIndex > 0 then
    begin
      FBuilder.Append(',');
    end;
    mFile := ACheckedFile;
    if AFinding.Related[mIndex].FileName <> '' then
    begin
      mFile := Default(TCheckedFile);
      mFile.Path := AFinding.Related[mIndex].FileName;
      mFile.FullPath := AFinding.Related[mIndex].FileName;
    end;
    FBuilder.Append('{"id":').Append(mIndex + 1).Append(',"physicalLocation":{"artifactLocation":');
    FBuilder.Append(SarifLocation(mFile, FSourceRoot)).Append('}');
    AppendRegion(AFinding.Related[mIndex].Range);
    FBuilder.Append('},"message":{"text":').Append(TFindingsOutput.JsonString(AFinding.Related[mIndex].Message));
    FBuilder.Append('}}');
  end;
  FBuilder.Append(']');
end;

/// <summary>Weg zum Befund (#2574) als codeFlows mit einem threadFlow, den GitHub Code Scanning als Pfad zeigt; ohne
/// Weg nichts. Ein Schritt ohne Dateinamen liegt in der geprüften Datei.</summary>
procedure TSarifWriter.AppendPath(const ACheckedFile: TCheckedFile; const AFinding: TRuleFinding);
var
  mIndex: Integer;
  mFile: TCheckedFile;
begin
  if AFinding.Path = nil then
  begin
    Exit;
  end;
  FBuilder.Append(',"codeFlows":[{"threadFlows":[{"locations":[');
  for mIndex := 0 to High(AFinding.Path) do
  begin
    if mIndex > 0 then
    begin
      FBuilder.Append(',');
    end;
    mFile := ACheckedFile;
    if AFinding.Path[mIndex].FileName <> '' then
    begin
      mFile := Default(TCheckedFile);
      mFile.Path := AFinding.Path[mIndex].FileName;
      mFile.FullPath := AFinding.Path[mIndex].FileName;
    end;
    FBuilder.Append('{"executionOrder":').Append(mIndex + 1).Append(',"location":{"physicalLocation":');
    FBuilder.Append('{"artifactLocation":').Append(SarifLocation(mFile, FSourceRoot)).Append('}');
    AppendRegion(AFinding.Path[mIndex].Range);
    FBuilder.Append('},"message":{"text":').Append(TFindingsOutput.JsonString(AFinding.Path[mIndex].Message));
    FBuilder.Append('}},"properties":{"kind":').Append(TFindingsOutput.JsonString(TFindingsOutput.StepKindName(
      AFinding.Path[mIndex].Kind))).Append('}}');
  end;
  FBuilder.Append(']}]}]');
end;

/// <summary>Ein Ergebnis mit Fingerabdrücken und Zustand gegenüber der Baseline.</summary>
procedure TSarifWriter.AppendMark(const ACheckedFile: TCheckedFile; const AMark: TBaselineMark);
var
  mFinding: TRuleFinding;
  mSeverity: TRuleSeverity;
begin
  mFinding := AMark.Finding;
  // Nicht mehr gefunden: Schweregrad aus dem Aufrufer, sonst der Standard der Regel.
  mSeverity := mFinding.Severity;
  if (AMark.State = TBaselineState.Absent) and (mFinding.Severity in [TRuleSeverity.Default, TRuleSeverity.Off]) then
  begin
    mSeverity := DefaultSeverityOf(mFinding.RuleId);
  end;
  FBuilder.Append('{"ruleId":').Append(TFindingsOutput.JsonString(mFinding.RuleId));
  FBuilder.Append(',"level":').Append(TFindingsOutput.JsonString(SarifLevel(mSeverity)));
  FBuilder.Append(',"message":{"text":').Append(TFindingsOutput.JsonString(MessageOf(mFinding)));
  FBuilder.Append('},"locations":[{"physicalLocation":{"artifactLocation":');
  FBuilder.Append(SarifLocation(ACheckedFile, FSourceRoot)).Append('}');
  // Nicht mehr gefunden: keine Stelle im aktuellen Text.
  if AMark.State <> TBaselineState.Absent then
  begin
    AppendRegion(mFinding.Range);
  end;
  FBuilder.Append('}}]');
  AppendRelated(ACheckedFile, mFinding);
  AppendPath(ACheckedFile, mFinding);
  FBuilder.Append(',"partialFingerprints":{"atlasBaseline/v1":');
  FBuilder.Append(TFindingsOutput.JsonString(Occurrence(FLineCounts, TRuleBaseline.SarifFingerprint(AMark))));
  FBuilder.Append(',"atlasContext/v1":').Append(TFindingsOutput.JsonString(Occurrence(FContextCounts,
    AMark.Context))).Append('}');
  if AMark.State <> TBaselineState.None then
  begin
    FBuilder.Append(',"baselineState":').Append(TFindingsOutput.JsonString(BaselineStateName(AMark.State)));
  end;
  if AMark.State = TBaselineState.Unchanged then
  begin
    FBuilder.Append(',"suppressions":[{"kind":"external","justification":').Append(
      TFindingsOutput.JsonString(cBaselineFileName)).Append('}]');
  end;
  FBuilder.Append(',"properties":{"confidence":').Append(TFindingsOutput.JsonString(
    ConfidenceName(mFinding.Confidence)));
  FBuilder.Append(',"detail":').Append(TFindingsOutput.JsonString(mFinding.Message));
  if AMark.Routine <> '' then
  begin
    FBuilder.Append(',"routine":').Append(TFindingsOutput.JsonString(AMark.Routine));
  end;
  FBuilder.Append('}}');
end;

procedure TSarifWriter.AppendFinding(const ACheckedFile: TCheckedFile; const AFinding: TRuleFinding);
begin
  FBuilder.Append('{"ruleId":').Append(TFindingsOutput.JsonString(AFinding.RuleId));
  FBuilder.Append(',"level":').Append(TFindingsOutput.JsonString(SarifLevel(AFinding.Severity)));
  FBuilder.Append(',"message":{"text":').Append(TFindingsOutput.JsonString(MessageOf(AFinding)));
  FBuilder.Append('},"locations":[{"physicalLocation":{"artifactLocation":');
  FBuilder.Append(SarifLocation(ACheckedFile, FSourceRoot)).Append('}');
  AppendRegion(AFinding.Range);
  FBuilder.Append('}}]');
  AppendRelated(ACheckedFile, AFinding);
  AppendPath(ACheckedFile, AFinding);
  FBuilder.Append(',"properties":{"confidence":').Append(TFindingsOutput.JsonString(
    ConfidenceName(AFinding.Confidence)));
  FBuilder.Append(',"detail":').Append(TFindingsOutput.JsonString(AFinding.Message));
  FBuilder.Append('}}');
end;

/// <summary>Ergebnisse einer Datei: mit Baseline die Marken, sonst die Treffer.</summary>
procedure TSarifWriter.AppendFile(const ACheckedFile: TCheckedFile);
var
  mMark: TBaselineMark;
  mFinding: TRuleFinding;
begin
  // Zähler je Datei: gleiche Treffer derselben Datei unterscheidet ":n".
  FLineCounts.Clear;
  FContextCounts.Clear;
  for mMark in ACheckedFile.Marks do
  begin
    Separate;
    AppendMark(ACheckedFile, mMark);
  end;
  if Length(ACheckedFile.Marks) > 0 then
  begin
    Exit;
  end;
  for mFinding in ACheckedFile.Findings do
  begin
    Separate;
    AppendFinding(ACheckedFile, mFinding);
  end;
end;

function TSarifWriter.Render(const AFiles: TArray<TCheckedFile>): string;
var
  mRule: TFindingRuleInfo;
  mCheckedFile: TCheckedFile;
  mRootUri: string;
begin
  FBuilder.Append('{"$schema":"https://json.schemastore.org/sarif-2.1.0.json","version":"2.1.0","runs":[{');
  FBuilder.Append('"tool":{"driver":{"name":').Append(TFindingsOutput.JsonString(TProductVersion.cName));
  FBuilder.Append(',"version":').Append(TFindingsOutput.JsonString(TProductVersion.cVersion));
  FBuilder.Append(',"informationUri":"https://github.com/xKnockOut/Atlas-IDE-Expert","rules":[');
  FFirst := True;
  for mRule in FRules do
  begin
    AppendRule(mRule);
  end;
  FBuilder.Append(']}}');
  if FSourceRoot <> '' then
  begin
    mRootUri := TFindingsOutput.FileUri(FSourceRoot);
    if mRootUri[Length(mRootUri)] <> '/' then
    begin
      mRootUri := mRootUri + '/';
    end;
    FBuilder.Append(',"originalUriBaseIds":{').Append(TFindingsOutput.JsonString(TFindingsOutput.cSourceRootId));
    FBuilder.Append(':{"uri":').Append(TFindingsOutput.JsonString(mRootUri)).Append('}}');
  end;
  FBuilder.Append(',"results":[');
  FFirst := True;
  for mCheckedFile in AFiles do
  begin
    AppendFile(mCheckedFile);
  end;
  FBuilder.Append(']}]}');
  Result := FBuilder.ToString;
end;

function RenderSarif(const AFiles: TArray<TCheckedFile>; const ARules: TArray<TFindingRuleInfo>;
  const ASourceRoot: string): string;
var
  mWriter: TSarifWriter;
begin
  mWriter := TSarifWriter.Create(ARules, ASourceRoot);
  try
    Result := mWriter.Render(AFiles);
  finally
    mWriter.Free;
  end;
end;

class function TFindingsOutput.Render(const AFiles: TArray<TCheckedFile>; AFormat: TFindingsFormat;
  const ARules: TArray<TFindingRuleInfo>; const ASourceRoot: string): string;
begin
  case AFormat of
    TFindingsFormat.Json:
      Result := RenderJson(AFiles);
    TFindingsFormat.Sarif:
      Result := RenderSarif(AFiles, ARules, ASourceRoot);
  else
    Result := RenderText(AFiles);
  end;
end;

class function TFindingsOutput.JsonWithIndex(const AFiles: TArray<TCheckedFile>; AIndexUnits: Integer): string;
var
  mJson: string;
begin
  mJson := RenderJson(AFiles);
  Result := Copy(mJson, 1, Length(mJson) - 1) + Format(',"indexUnits":%d}', [AIndexUnits]);
end;

class function TFindingsOutput.FileUri(const AFullPath: string): string;
var
  mPath: string;
begin
  mPath := UriPath(AFullPath);
  // UNC-Pfad \\server\freigabe wird zu file://server/freigabe.
  if Copy(mPath, 1, 2) = '//' then
  begin
    Exit('file:' + EncodeUri(mPath));
  end;
  if Copy(mPath, 1, 1) <> '/' then
  begin
    mPath := '/' + mPath;
  end;
  Result := 'file://' + EncodeUri(mPath);
end;

class function TFindingsOutput.SeverityName(ASeverity: TRuleSeverity): string;
begin
  Result := Atlas.Common.Findings.Contract.SeverityName(ASeverity);
end;

class function TFindingsOutput.ConfidenceText(AConfidence: TRuleConfidence): string;
begin
  Result := cConfidences[AConfidence].Text;
end;

class function TFindingsOutput.JsonString(const AText: string): string;
begin
  Result := TJsonText.Quote(AText);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Findings.Output', cTexts);
  TAtlasTextTables.Add('Atlas.Common.Findings.Output.Confidences', cConfidences);

end.
