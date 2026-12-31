/// <summary>CI-Formate des Kommandozeilen-Linters (github, gitlab, checkstyle, junit; #1432, #1433).</summary>
/// <remarks>
/// CI-Formate des Kommandozeilen-Linters neben Text, JSON und SARIF (Atlas.Common.Findings.Output):
///
/// - github (#1432): je Treffer ein Workflow-Befehl "::error|warning|notice file=…,line=…,col=…,endLine=…,
///   endColumn=…,title=&lt;Regel&gt;::&lt;Meldung&gt;". GitHub zeigt ihn als Anmerkung an der Zeile im Pull Request.
///   Daten
///   kodieren %, CR und LF, Eigenschaften zusätzlich ":" und ",". Weil GitHub je Schritt nur wenige Anmerkungen
///   zeigt, liefert GithubSummary eine Markdown-Zusammenfassung für $GITHUB_STEP_SUMMARY (Anzahl je Regel und
///   Schweregrad, Tabelle der ersten cSummaryRows Treffer mit Link auf die Zeile). Die Datei schreibt der
///   Aufrufer.
/// - gitlab (#1433): GitLab Code Quality, ein JSON-Array mit description, check_name, fingerprint, severity und
///   location. Der Fingerabdruck nimmt den Baseline-Fingerabdruck wie SARIF ("atlasBaseline/v1": Regel, Routine,
///   Zeileninhalt) samt Datei und ":n" für den n-ten gleichen Treffer; er bleibt gleich, wenn sich der Treffer nur
///   verschiebt. Dafür braucht der Aufrufer TCheckedFile.Marks; Einträge der Baseline (unverändert, nicht mehr
///   gefunden) fehlen wie bei Text und JSON.
/// - checkstyle (#1433): Checkstyle-XML, je geprüfte Datei ein &lt;file&gt;, je Treffer ein &lt;error&gt;.
/// - junit (#1433): JUnit-XML, je Regel eine testsuite mit einem fehlschlagenden testcase je Treffer ab --fail-on;
///   die Suite "files" trägt je geprüfte Datei ohne solchen Treffer einen bestandenen testcase.
///
/// Eine nicht lesbare Datei (TCheckedFile.Error) steht in Checkstyle als Fehler mit der Quelle atlas.read-error und in
/// JUnit in der Suite "files" als testcase mit error: Der Bericht soll nicht vollständig aussehen.
///
/// Positionen beginnen bei 1, Pfade sind relativ zur Quellwurzel (--source-root) mit "/"; Dateien außerhalb
/// stehen mit dem Pfad des Laufs da.</remarks>
unit Atlas.Common.Findings.Output.Ci;

interface

uses
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output;

type
  /// <summary>Wert einer Umgebungsvariable; '' = nicht gesetzt.</summary>
  TEnvironmentLookup = reference to function(const AName: string): string;

  TCiOutput = class
  public const
    /// <summary>Höchstzahl der Treffer in der Tabelle der GitHub-Zusammenfassung.</summary>
    cSummaryRows = 100;
  public
    /// <summary>Wie TFindingsOutput.Render, dazu die CI-Formate; AFailOn bestimmt bei JUnit, welche Treffer als
    /// Fehlschlag zählen.</summary>
    class function Render(const AFiles: TArray<TCheckedFile>; AFormat: TFindingsFormat;
      const ARules: TArray<TFindingRuleInfo>; const ASourceRoot: string; AFailOn: TFailOn): string; static;
    /// <summary>Daten eines Workflow-Befehls (Text nach "::"): %, CR und LF kodiert.</summary>
    class function GithubData(const AText: string): string; static;
    /// <summary>Wert einer Eigenschaft eines Workflow-Befehls: wie GithubData, dazu ":" und ",".</summary>
    class function GithubProperty(const AText: string): string; static;
    /// <summary>Pfad mit "/" relativ zu ASourceRoot; außerhalb der Wurzel oder ohne sie ACheckedFile.Path.</summary>
    class function RelativePath(const ACheckedFile: TCheckedFile; const ASourceRoot: string): string; static;
    /// <summary>Je Treffer ein Workflow-Befehl ::error, ::warning bzw. ::notice mit Datei relativ zu ASourceRoot,
    /// Zeilen und Spalten ab 1, Regel als title und Meldung; eine Zeile je Treffer.</summary>
    class function RenderGithub(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string; static;
    /// <summary>Markdown für $GITHUB_STEP_SUMMARY. ALinkBase: Anfang der Links auf Dateien mit "/" am Ende (etwa
    /// https://github.com/o/r/blob/&lt;sha&gt;/); '' = Stellen ohne Link.</summary>
    class function GithubSummary(const AFiles: TArray<TCheckedFile>;
      const ASourceRoot, ALinkBase: string): string; static;
    /// <summary>Zusammenfassung für $GITHUB_STEP_SUMMARY (#1432): False ohne die Variable, sonst AFileName aus ihr
    /// und ASummary wie GithubSummary. Links auf GITHUB_SERVER_URL/GITHUB_REPOSITORY/blob/GITHUB_SHA/, wenn alle
    /// drei gesetzt sind.</summary>
    class function TryStepSummary(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string;
      const AEnvironment: TEnvironmentLookup; out AFileName, ASummary: string): Boolean; static;
    /// <summary>GitLab Code Quality: JSON-Array mit Beschreibung, Regel, Fingerabdruck, Schweregrad und Ort je
    /// Treffer.</summary>
    class function RenderGitlab(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string; static;
    /// <summary>Checkstyle-XML: je geprüfter Datei ein file-Element, je Treffer ein error mit Zeile, Spalte,
    /// Schweregrad, Meldung und Quelle atlas.&lt;Regel&gt;.</summary>
    class function RenderCheckstyle(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string; static;
    /// <summary>JUnit-XML: je Regel eine Testsuite mit den Treffern als Fehlschlag, soweit sie nach AFailOn zählen,
    /// dazu eine Suite der Dateien ohne solche Treffer.</summary>
    class function RenderJunit(const AFiles: TArray<TCheckedFile>; AFailOn: TFailOn;
      const ASourceRoot: string): string; static;
    /// <summary>Text für XML-Inhalt und Attribute; Steuerzeichen außer Tab, CR und LF entfallen (XML 1.0).
    /// </summary>
    class function XmlText(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Product.Version,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Chars,
  Atlas.Common.Severity.Contract,
  Atlas.Text.PathKeys;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der GitHub-Zusammenfassung in beiden Sprachen (#1458).</summary>
  TCiText = (Title, None, RuleHeader, TableHeader, More);

const
  cTexts: array[TCiText] of TAtlasText = (
    (De: '## Atlas: %d Befunde in %d von %d Dateien'; En: '## Atlas: %d findings in %d of %d files'),
    (De: 'Keine Befunde.'; En: 'No findings.'),
    (De: '| Regel | Fehler | Warnungen | Infos | Hinweise | Summe |'; En: '| Rule | Errors | Warnings | Infos | Hints | Total |'),
    (De: '| Stelle | Schweregrad | Regel | Meldung |'; En: '| Location | Severity | Rule | Message |'),
    (De: '_Die ersten %d von %d Befunden._'; En: '_The first %d of %d findings._'));

{$SCOPEDENUMS OFF}

const
  cFilesSuite = 'files';
  /// <summary>Quelle des Eintrags einer nicht lesbaren Datei in Checkstyle; keine Regel des Katalogs.</summary>
  cReadError = 'read-error';

function SlashPath(const APath: string): string;
begin
  Result := StringReplace(APath, '\', '/', [rfReplaceAll]);
end;

/// <summary>Zeile und Spalte ab 1.</summary>
function LineOf(const AFinding: TRuleFinding): Integer;
begin
  Result := AFinding.Range.StartPos.Line + 1;
end;

function ColumnOf(const AFinding: TRuleFinding): Integer;
begin
  Result := AFinding.Range.StartPos.Character + 1;
end;

/// <summary>Erreicht AFinding den Schweregrad aus --fail-on? Wie TFindingsOutput.ExitCode.</summary>
function Fails(const AFinding: TRuleFinding; AFailOn: TFailOn): Boolean;
begin
  case AFailOn of
    TFailOn.Error:
      Result := AFinding.Severity = TRuleSeverity.Error;
    TFailOn.Warning:
      Result := AFinding.Severity in [TRuleSeverity.Error, TRuleSeverity.Warning];
  else
    Result := False;
  end;
end;

{ TCiOutput }

class function TCiOutput.Render(const AFiles: TArray<TCheckedFile>; AFormat: TFindingsFormat;
  const ARules: TArray<TFindingRuleInfo>; const ASourceRoot: string; AFailOn: TFailOn): string;
begin
  case AFormat of
    TFindingsFormat.Github:
      Result := RenderGithub(AFiles, ASourceRoot);
    TFindingsFormat.Gitlab:
      Result := RenderGitlab(AFiles, ASourceRoot);
    TFindingsFormat.Checkstyle:
      Result := RenderCheckstyle(AFiles, ASourceRoot);
    TFindingsFormat.Junit:
      Result := RenderJunit(AFiles, AFailOn, ASourceRoot);
  else
    Result := TFindingsOutput.Render(AFiles, AFormat, ARules, ASourceRoot);
  end;
end;

class function TCiOutput.GithubData(const AText: string): string;
begin
  Result := TTextChars.ReplaceAll(AText, ['%', '%25', #13#10, '%0D%0A', #13, '%0D', #10, '%0A']);
end;

class function TCiOutput.GithubProperty(const AText: string): string;
begin
  Result := TTextChars.ReplaceAll(GithubData(AText), [':', '%3A', ',', '%2C']);
end;

class function TCiOutput.RelativePath(const ACheckedFile: TCheckedFile; const ASourceRoot: string): string;
var
  mPath, mRoot: string;
begin
  mPath := SlashPath(ACheckedFile.FullPath);
  mRoot := SlashPath(ASourceRoot);
  if (mRoot <> '') and (mRoot[Length(mRoot)] <> '/') then
  begin
    mRoot := mRoot + '/';
  end;
  // Windows-Pfade unterscheiden keine Groß- und Kleinschreibung (wie TFindingsOutput.SarifUri).
  if TPathKeys.IsInside(mPath, mRoot) then
  begin
    Result := Copy(mPath, Length(mRoot) + 1, MaxInt);
  end
  else
  begin
    Result := SlashPath(ACheckedFile.Path);
  end;
end;

function GithubCommand(ASeverity: TRuleSeverity): string;
begin
  case ASeverity of
    TRuleSeverity.Error:
      Result := 'error';
    TRuleSeverity.Warning:
      Result := 'warning';
  else
    Result := 'notice';
  end;
end;

class function TCiOutput.RenderGithub(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string;
var
  mBuilder: TStringBuilder;
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mPath: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mCheckedFile in AFiles do
    begin
      mPath := GithubProperty(RelativePath(mCheckedFile, ASourceRoot));
      for mFinding in mCheckedFile.Findings do
      begin
        mBuilder.Append('::').Append(GithubCommand(mFinding.Severity));
        mBuilder.Append(' file=').Append(mPath);
        mBuilder.Append(',line=').Append(LineOf(mFinding));
        mBuilder.Append(',col=').Append(ColumnOf(mFinding));
        mBuilder.Append(',endLine=').Append(mFinding.Range.EndPos.Line + 1);
        mBuilder.Append(',endColumn=').Append(mFinding.Range.EndPos.Character + 1);
        mBuilder.Append(',title=').Append(GithubProperty(mFinding.RuleId));
        mBuilder.Append('::').Append(GithubData(mFinding.Message));
        mBuilder.Append(sLineBreak);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Zelle einer Markdown-Tabelle: "|" maskiert, Zeilenumbrüche als Leerzeichen.</summary>
function MarkdownCell(const AText: string): string;
begin
  // ReplaceAll ersetzt Paar für Paar: & steht vor <, damit das & aus &lt; nicht noch einmal ersetzt wird.
  Result := TTextChars.ReplaceAll(AText, [#13#10, ' ', #13, ' ', #10, ' ', '|', '\|', '&', '&amp;', '<', '&lt;']);
end;

type
  /// <summary>Anzahl der Treffer einer Regel je Schweregrad (Off und Default bleiben leer).</summary>
  TRuleCounts = record
    Errors, Warnings, Infos, Hints: Integer;
    procedure Add(ASeverity: TRuleSeverity);
    function Total: Integer;
  end;

procedure TRuleCounts.Add(ASeverity: TRuleSeverity);
begin
  case ASeverity of
    TRuleSeverity.Error:
      Inc(Errors);
    TRuleSeverity.Warning:
      Inc(Warnings);
    TRuleSeverity.Information:
      Inc(Infos);
    TRuleSeverity.Hint:
      Inc(Hints);
    TRuleSeverity.Default, TRuleSeverity.Off:
      ; // Kein Treffer-Schweregrad, zählt nicht.
  end;
end;

function TRuleCounts.Total: Integer;
begin
  Result := Errors + Warnings + Infos + Hints;
end;

type
  TRuleCountMap = TDictionary<string, TRuleCounts>;

/// <summary>Zählt die Treffer je Regel; liefert die Summe, AFilesWithFindings die Dateien mit Treffern.</summary>
function CountFindings(const AFiles: TArray<TCheckedFile>; ACounts: TRuleCountMap;
  out AFilesWithFindings: Integer): Integer;
var
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mRuleCounts: TRuleCounts;
begin
  Result := 0;
  AFilesWithFindings := 0;
  for mCheckedFile in AFiles do
  begin
    if Length(mCheckedFile.Findings) > 0 then
    begin
      Inc(AFilesWithFindings);
    end;
    for mFinding in mCheckedFile.Findings do
    begin
      Inc(Result);
      if not ACounts.TryGetValue(mFinding.RuleId, mRuleCounts) then
      begin
        mRuleCounts := Default(TRuleCounts);
      end;
      mRuleCounts.Add(mFinding.Severity);
      ACounts.AddOrSetValue(mFinding.RuleId, mRuleCounts);
    end;
  end;
end;

/// <summary>Tabelle der Anzahl je Regel, nach Regel sortiert.</summary>
procedure AppendRuleTable(ABuilder: TStringBuilder; ACounts: TRuleCountMap);
var
  mRules: TArray<string>;
  mRule: string;
  mRuleCounts: TRuleCounts;
begin
  ABuilder.Append(cTexts[TCiText.RuleHeader].Text).Append(sLineBreak);
  ABuilder.Append('|---|---:|---:|---:|---:|---:|').Append(sLineBreak);
  mRules := ACounts.Keys.ToArray;
  TArray.Sort<string>(mRules, TComparer<string>.Default);
  for mRule in mRules do
  begin
    mRuleCounts := ACounts[mRule];
    ABuilder.Append(Format('| `%s` | %d | %d | %d | %d | %d |', [MarkdownCell(mRule), mRuleCounts.Errors,
      mRuleCounts.Warnings, mRuleCounts.Infos, mRuleCounts.Hints, mRuleCounts.Total])).Append(sLineBreak);
  end;
end;

/// <summary>Zeile der Treffertabelle; mit ALinkTarget (kodierter Pfad ab ALinkBase) verlinkt die Stelle auf die
/// Zeile.</summary>
procedure AppendFindingRow(ABuilder: TStringBuilder; const APath, ALinkTarget: string; const AFinding: TRuleFinding);
var
  mPlace: string;
begin
  mPlace := MarkdownCell(APath + ':' + IntToStr(LineOf(AFinding)));
  if ALinkTarget <> '' then
  begin
    mPlace := '[' + mPlace + '](' + ALinkTarget + '#L' + IntToStr(LineOf(AFinding)) + ')';
  end;
  ABuilder.Append('| ').Append(mPlace).Append(' | ');
  ABuilder.Append(TFindingsOutput.SeverityName(AFinding.Severity)).Append(' | `');
  ABuilder.Append(MarkdownCell(AFinding.RuleId)).Append('` | ');
  ABuilder.Append(MarkdownCell(AFinding.Message)).Append(' |').Append(sLineBreak);
end;

/// <summary>Ziel des Links auf ACheckedFile: ALinkBase und der Pfad relativ zu ASourceRoot, prozentkodiert (#1432);
/// '' ohne ALinkBase oder außerhalb der Wurzel.</summary>
function LinkTarget(const ACheckedFile: TCheckedFile; const ASourceRoot, ALinkBase: string): string;
var
  mRelative: Boolean;
  mUri: string;
begin
  Result := '';
  if ALinkBase = '' then
  begin
    Exit;
  end;
  mUri := TFindingsOutput.SarifUri(ACheckedFile.FullPath, ASourceRoot, mRelative);
  if mRelative then
  begin
    Result := ALinkBase + mUri;
  end;
end;

/// <summary>Tabelle der ersten cSummaryRows Treffer; liefert die Anzahl der Zeilen.</summary>
function AppendFindingTable(ABuilder: TStringBuilder; const AFiles: TArray<TCheckedFile>;
  const ASourceRoot, ALinkBase: string): Integer;
var
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mPath, mLinkTarget: string;
begin
  ABuilder.Append(cTexts[TCiText.TableHeader].Text).Append(sLineBreak);
  ABuilder.Append('|---|---|---|---|').Append(sLineBreak);
  Result := 0;
  for mCheckedFile in AFiles do
  begin
    mPath := TCiOutput.RelativePath(mCheckedFile, ASourceRoot);
    mLinkTarget := LinkTarget(mCheckedFile, ASourceRoot, ALinkBase);
    for mFinding in mCheckedFile.Findings do
    begin
      if Result = TCiOutput.cSummaryRows then
      begin
        Break;
      end;
      Inc(Result);
      AppendFindingRow(ABuilder, mPath, mLinkTarget, mFinding);
    end;
  end;
end;

class function TCiOutput.GithubSummary(const AFiles: TArray<TCheckedFile>;
  const ASourceRoot, ALinkBase: string): string;
var
  mBuilder: TStringBuilder;
  mCounts: TRuleCountMap;
  mTotal, mFilesWithFindings, mRows: Integer;
begin
  mBuilder := nil;
  mCounts := TRuleCountMap.Create;
  try
    mBuilder := TStringBuilder.Create;
    mTotal := CountFindings(AFiles, mCounts, mFilesWithFindings);
    mBuilder.Append(cTexts[TCiText.Title].Fmt([mTotal, mFilesWithFindings, Length(AFiles)])).Append(sLineBreak);
    mBuilder.Append(sLineBreak);
    if mTotal = 0 then
    begin
      mBuilder.Append(cTexts[TCiText.None].Text).Append(sLineBreak);
      Exit(mBuilder.ToString);
    end;
    AppendRuleTable(mBuilder, mCounts);
    mBuilder.Append(sLineBreak);
    mRows := AppendFindingTable(mBuilder, AFiles, ASourceRoot, ALinkBase);
    if mTotal > mRows then
    begin
      mBuilder.Append(sLineBreak).Append(cTexts[TCiText.More].Fmt([mRows, mTotal])).Append(sLineBreak);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
    mCounts.Free;
  end;
end;

class function TCiOutput.TryStepSummary(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string;
  const AEnvironment: TEnvironmentLookup; out AFileName, ASummary: string): Boolean;
var
  mLinkBase: string;
begin
  AFileName := AEnvironment('GITHUB_STEP_SUMMARY');
  ASummary := '';
  Result := AFileName <> '';
  if not Result then
  begin
    Exit;
  end;
  mLinkBase := '';
  if (AEnvironment('GITHUB_SERVER_URL') <> '') and (AEnvironment('GITHUB_REPOSITORY') <> '') and
    (AEnvironment('GITHUB_SHA') <> '') then
  begin
    mLinkBase := AEnvironment('GITHUB_SERVER_URL') + '/' + AEnvironment('GITHUB_REPOSITORY') + '/blob/' +
      AEnvironment('GITHUB_SHA') + '/';
  end;
  ASummary := GithubSummary(AFiles, ASourceRoot, mLinkBase);
end;

function GitlabSeverity(ASeverity: TRuleSeverity): string;
begin
  case ASeverity of
    TRuleSeverity.Error:
      Result := 'critical';
    TRuleSeverity.Warning:
      Result := 'major';
    TRuleSeverity.Information:
      Result := 'minor';
  else
    Result := 'info';
  end;
end;

type
  /// <summary>Schreibt das JSON-Array von GitLab Code Quality.</summary>
  TGitlabWriter = class
  private
    FBuilder: TStringBuilder;
    FCounts: TDictionary<string, Integer>;
    FSourceRoot: string;
    FFirst: Boolean;
    function Occurrence(const AKey: string): string;
    procedure Append(const APath: string; const AFinding: TRuleFinding; const ABaseKey: string);
  public
    constructor Create(const ASourceRoot: string);
    destructor Destroy; override;
    function Render(const AFiles: TArray<TCheckedFile>): string;
  end;

constructor TGitlabWriter.Create(const ASourceRoot: string);
begin
  inherited Create;
  FSourceRoot := ASourceRoot;
  FBuilder := TStringBuilder.Create;
  FCounts := TDictionary<string, Integer>.Create;
end;

destructor TGitlabWriter.Destroy;
begin
  FCounts.Free;
  FBuilder.Free;
  inherited Destroy;
end;

function TGitlabWriter.Occurrence(const AKey: string): string;
var
  mCount: Integer;
begin
  if not FCounts.TryGetValue(AKey, mCount) then
  begin
    mCount := 0;
  end;
  Inc(mCount);
  FCounts.AddOrSetValue(AKey, mCount);
  Result := AKey + ':' + IntToStr(mCount);
end;

procedure TGitlabWriter.Append(const APath: string; const AFinding: TRuleFinding; const ABaseKey: string);
begin
  if not FFirst then
  begin
    FBuilder.Append(',');
  end;
  FFirst := False;
  FBuilder.Append('{"description":').Append(TFindingsOutput.JsonString(AFinding.Message));
  FBuilder.Append(',"check_name":').Append(TFindingsOutput.JsonString(AFinding.RuleId));
  // Datei in den Abdruck: GitLab vergleicht die Abdrücke über den ganzen Bericht.
  FBuilder.Append(',"fingerprint":').Append(TFindingsOutput.JsonString(
    Occurrence(TRuleBaseline.Fnv1aHex(LowerCase(APath)) + '-' + ABaseKey)));
  FBuilder.Append(',"severity":').Append(TFindingsOutput.JsonString(GitlabSeverity(AFinding.Severity)));
  FBuilder.Append(',"location":{"path":').Append(TFindingsOutput.JsonString(APath));
  FBuilder.Append(',"lines":{"begin":').Append(LineOf(AFinding)).Append('}}}');
end;

function TGitlabWriter.Render(const AFiles: TArray<TCheckedFile>): string;
var
  mCheckedFile: TCheckedFile;
  mMark: TBaselineMark;
  mFinding: TRuleFinding;
  mPath: string;
begin
  FBuilder.Append('[');
  FFirst := True;
  for mCheckedFile in AFiles do
  begin
    mPath := TCiOutput.RelativePath(mCheckedFile, FSourceRoot);
    if Length(mCheckedFile.Marks) > 0 then
    begin
      for mMark in mCheckedFile.Marks do
      begin
        // Wie Text und JSON nur die neuen Treffer: die der Baseline fehlen.
        if mMark.State in [TBaselineState.None, TBaselineState.New] then
        begin
          Append(mPath, mMark.Finding, TRuleBaseline.SarifFingerprint(mMark));
        end;
      end;
    end
    else
    begin
      // Ohne Fingerabdrücke des Aufrufers: Regel, Zeile und Meldung (ändert sich, wenn der Treffer wandert).
      for mFinding in mCheckedFile.Findings do
      begin
        Append(mPath, mFinding, TRuleBaseline.Fnv1aHex(LowerCase(mFinding.RuleId) + #0 + IntToStr(LineOf(mFinding)) + #0 +
          mFinding.Message));
      end;
    end;
  end;
  FBuilder.Append(']');
  Result := FBuilder.ToString;
end;

class function TCiOutput.RenderGitlab(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string;
var
  mWriter: TGitlabWriter;
begin
  mWriter := TGitlabWriter.Create(ASourceRoot);
  try
    Result := mWriter.Render(AFiles);
  finally
    mWriter.Free;
  end;
end;

class function TCiOutput.XmlText(const AText: string): string;
var
  mBuilder: TStringBuilder;
  C: Char;
begin
  mBuilder := TStringBuilder.Create;
  try
    for C in AText do
    begin
      case C of
        '&':
          mBuilder.Append('&amp;');
        '<':
          mBuilder.Append('&lt;');
        '>':
          mBuilder.Append('&gt;');
        '"':
          mBuilder.Append('&quot;');
        '''':
          mBuilder.Append('&apos;');
        #9:
          mBuilder.Append('&#9;');
        #10:
          mBuilder.Append('&#10;');
        #13:
          mBuilder.Append('&#13;');
        #0..#8, #11, #12, #14..#31:
          ; // in XML 1.0 nicht erlaubt
      else
        mBuilder.Append(C);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

const
  cXmlHeader = '<?xml version="1.0" encoding="UTF-8"?>';

function CheckstyleSeverity(ASeverity: TRuleSeverity): string;
begin
  case ASeverity of
    TRuleSeverity.Error:
      Result := 'error';
    TRuleSeverity.Warning:
      Result := 'warning';
  else
    Result := 'info';
  end;
end;

/// <summary>Ein error-Element von Checkstyle; Zeile und Spalte ab 1.</summary>
function CheckstyleError(ALine, AColumn: Integer; const ASeverity, AMessage, ASource: string): string;
begin
  Result := Format('    <error line="%d" column="%d" severity="%s" message="%s" source="atlas.%s"/>',
    [ALine, AColumn, ASeverity, TCiOutput.XmlText(AMessage), TCiOutput.XmlText(ASource)]);
end;

class function TCiOutput.RenderCheckstyle(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string;
var
  mBuilder: TStringBuilder;
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(cXmlHeader).Append(sLineBreak);
    mBuilder.Append('<checkstyle version="').Append(XmlText(TProductVersion.cVersion)).Append('">').Append(sLineBreak);
    for mCheckedFile in AFiles do
    begin
      mBuilder.Append('  <file name="').Append(XmlText(RelativePath(mCheckedFile, ASourceRoot))).Append('"');
      if (Length(mCheckedFile.Findings) = 0) and (mCheckedFile.Error = '') then
      begin
        mBuilder.Append('/>').Append(sLineBreak);
        Continue;
      end;
      mBuilder.Append('>').Append(sLineBreak);
      if mCheckedFile.Error <> '' then
      begin
        mBuilder.Append(CheckstyleError(1, 1, 'error', mCheckedFile.Error, cReadError)).Append(sLineBreak);
      end;
      for mFinding in mCheckedFile.Findings do
      begin
        mBuilder.Append(CheckstyleError(LineOf(mFinding), ColumnOf(mFinding), CheckstyleSeverity(mFinding.Severity),
          mFinding.Message, mFinding.RuleId)).Append(sLineBreak);
      end;
      mBuilder.Append('  </file>').Append(sLineBreak);
    end;
    mBuilder.Append('</checkstyle>').Append(sLineBreak);
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

type
  /// <summary>Fehlschlagender Testfall: ein Treffer ab --fail-on.</summary>
  TJunitFailure = record
    Path: string;
    Finding: TRuleFinding;
  end;

function JunitCase(const AFailure: TJunitFailure): string;
var
  mName, mSeverity: string;
begin
  mName := Format('%s:%d:%d', [AFailure.Path, LineOf(AFailure.Finding), ColumnOf(AFailure.Finding)]);
  mSeverity := TFindingsOutput.SeverityName(AFailure.Finding.Severity);
  Result := Format('    <testcase name="%s" classname="%s" file="%s" line="%d"><failure type="%s" message="%s">' +
    '%s(%d,%d): %s %s: %s</failure></testcase>', [TCiOutput.XmlText(mName),
    TCiOutput.XmlText(AFailure.Finding.RuleId), TCiOutput.XmlText(AFailure.Path), LineOf(AFailure.Finding),
    mSeverity, TCiOutput.XmlText(AFailure.Finding.Message), TCiOutput.XmlText(AFailure.Path),
    LineOf(AFailure.Finding), ColumnOf(AFailure.Finding), mSeverity, TCiOutput.XmlText(AFailure.Finding.RuleId),
    TCiOutput.XmlText(AFailure.Finding.Message)]);
end;

type
  TJunitSuites = TObjectDictionary<string, TList<TJunitFailure>>;

/// <summary>Testfall der Suite cFilesSuite: bestanden, mit AError nicht ausgeführt, weil die Datei nicht lesbar war.
/// </summary>
function JunitFileCase(const APath, AError: string): string;
begin
  Result := Format('    <testcase name="%s" classname="%s" file="%s"', [TCiOutput.XmlText(APath), cFilesSuite,
    TCiOutput.XmlText(APath)]);
  if AError = '' then
  begin
    Result := Result + '/>';
  end
  else
  begin
    Result := Result + Format('><error type="read" message="%s"/></testcase>', [TCiOutput.XmlText(AError)]);
  end;
end;

/// <summary>Attribut errors für AErrors nicht lesbare Dateien; '' ohne.</summary>
function JunitErrors(AErrors: Integer): string;
begin
  Result := '';
  if AErrors > 0 then
  begin
    Result := Format(' errors="%d"', [AErrors]);
  end;
end;

/// <summary>Ordnet die Treffer ab AFailOn ihrer Regel zu; für Dateien ohne solche Treffer kommt ein Testfall nach
/// AFileCases, AErrors zählt darunter die nicht lesbaren. Liefert die Anzahl der Treffer.</summary>
function CollectJunitFailures(const AFiles: TArray<TCheckedFile>; AFailOn: TFailOn; const ASourceRoot: string;
  ASuites: TJunitSuites; AFileCases: TList<string>; out AErrors: Integer): Integer;
var
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mFailure: TJunitFailure;
  mList: TList<TJunitFailure>;
  mFileFails: Boolean;
begin
  Result := 0;
  AErrors := 0;
  for mCheckedFile in AFiles do
  begin
    mFailure.Path := TCiOutput.RelativePath(mCheckedFile, ASourceRoot);
    mFileFails := False;
    for mFinding in mCheckedFile.Findings do
    begin
      if not Fails(mFinding, AFailOn) then
      begin
        Continue;
      end;
      mFileFails := True;
      Inc(Result);
      if not ASuites.TryGetValue(mFinding.RuleId, mList) then
      begin
        mList := TList<TJunitFailure>.Create;
        ASuites.Add(mFinding.RuleId, mList);
      end;
      mFailure.Finding := mFinding;
      mList.Add(mFailure);
    end;
    if not mFileFails or (mCheckedFile.Error <> '') then
    begin
      AFileCases.Add(JunitFileCase(mFailure.Path, mCheckedFile.Error));
      Inc(AErrors, Ord(mCheckedFile.Error <> ''));
    end;
  end;
end;

/// <summary>Je Regel eine testsuite mit ihren fehlschlagenden Testfällen, nach Regel sortiert.</summary>
procedure AppendJunitRuleSuites(ABuilder: TStringBuilder; ASuites: TJunitSuites);
var
  mRules: TArray<string>;
  mRule: string;
  mList: TList<TJunitFailure>;
  mFailure: TJunitFailure;
begin
  mRules := ASuites.Keys.ToArray;
  TArray.Sort<string>(mRules, TComparer<string>.Default);
  for mRule in mRules do
  begin
    mList := ASuites[mRule];
    ABuilder.Append(Format('  <testsuite name="%s" tests="%d" failures="%d">',
      [TCiOutput.XmlText(mRule), mList.Count, mList.Count])).Append(sLineBreak);
    for mFailure in mList do
    begin
      ABuilder.Append(JunitCase(mFailure)).Append(sLineBreak);
    end;
    ABuilder.Append('  </testsuite>').Append(sLineBreak);
  end;
end;

/// <summary>Suite cFilesSuite mit den Testfällen AFileCases (JunitFileCase), davon AErrors nicht lesbar.</summary>
procedure AppendJunitFileSuite(ABuilder: TStringBuilder; AFileCases: TList<string>; AErrors: Integer);
var
  mCase: string;
begin
  if AFileCases.Count = 0 then
  begin
    Exit;
  end;
  ABuilder.Append(Format('  <testsuite name="%s" tests="%d" failures="0"%s>', [cFilesSuite, AFileCases.Count,
    JunitErrors(AErrors)]));
  ABuilder.Append(sLineBreak);
  for mCase in AFileCases do
  begin
    ABuilder.Append(mCase).Append(sLineBreak);
  end;
  ABuilder.Append('  </testsuite>').Append(sLineBreak);
end;

class function TCiOutput.RenderJunit(const AFiles: TArray<TCheckedFile>; AFailOn: TFailOn;
  const ASourceRoot: string): string;
var
  mBuilder: TStringBuilder;
  mSuites: TJunitSuites;
  mFileCases: TList<string>;
  mFailures, mErrors: Integer;
begin
  mFileCases := nil;
  mBuilder := nil;
  mSuites := TJunitSuites.Create([doOwnsValues]);
  try
    mFileCases := TList<string>.Create;
    mBuilder := TStringBuilder.Create;
    mFailures := CollectJunitFailures(AFiles, AFailOn, ASourceRoot, mSuites, mFileCases, mErrors);
    mBuilder.Append(cXmlHeader).Append(sLineBreak);
    mBuilder.Append(Format('<testsuites name="Atlas" tests="%d" failures="%d"%s>',
      [mFailures + mFileCases.Count, mFailures, JunitErrors(mErrors)])).Append(sLineBreak);
    AppendJunitRuleSuites(mBuilder, mSuites);
    AppendJunitFileSuite(mBuilder, mFileCases, mErrors);
    mBuilder.Append('</testsuites>').Append(sLineBreak);
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
    mFileCases.Free;
    mSuites.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Findings.Output.Ci', cTexts);

end.
