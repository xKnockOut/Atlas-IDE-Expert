unit Atlas.Common.Findings.Output.Ci;

// CI-Formate des Kommandozeilen-Linters neben Text, JSON und SARIF (Atlas.Common.Findings.Output):
//
// - github (#1432): je Treffer ein Workflow-Befehl "::error|warning|notice file=…,line=…,col=…,endLine=…,
//   endColumn=…,title=<Regel>::<Meldung>". GitHub zeigt ihn als Anmerkung an der Zeile im Pull Request. Daten
//   kodieren %, CR und LF, Eigenschaften zusätzlich ":" und ",". Weil GitHub je Schritt nur wenige Anmerkungen
//   zeigt, liefert GithubSummary eine Markdown-Zusammenfassung für $GITHUB_STEP_SUMMARY (Anzahl je Regel und
//   Schweregrad, Tabelle der ersten cSummaryRows Treffer mit Link auf die Zeile). Die Datei schreibt der
//   Aufrufer.
// - gitlab (#1433): GitLab Code Quality, ein JSON-Array mit description, check_name, fingerprint, severity und
//   location. Der Fingerabdruck nimmt den Baseline-Fingerabdruck wie SARIF ("atlasBaseline/v1": Regel, Routine,
//   Zeileninhalt) samt Datei und ":n" für den n-ten gleichen Treffer; er bleibt gleich, wenn sich der Treffer nur
//   verschiebt. Dafür braucht der Aufrufer TCheckedFile.Marks; Einträge der Baseline (unverändert, nicht mehr
//   gefunden) fehlen wie bei Text und JSON.
// - checkstyle (#1433): Checkstyle-XML, je geprüfte Datei ein <file>, je Treffer ein <error>.
// - junit (#1433): JUnit-XML, je Regel eine testsuite mit einem fehlschlagenden testcase je Treffer ab --fail-on;
//   die Suite "files" trägt je geprüfte Datei ohne solchen Treffer einen bestandenen testcase.
//
// Positionen beginnen bei 1, Pfade sind relativ zur Quellwurzel (--source-root) mit "/"; Dateien außerhalb
// stehen mit dem Pfad des Laufs da.

interface

uses
  Atlas.Common.Findings.Output;

type
  TCiOutput = class
  public const
    /// <summary>Höchstzahl der Treffer in der Tabelle der GitHub-Zusammenfassung.</summary>
    cSummaryRows = 100;
  public
    /// <summary>Daten eines Workflow-Befehls (Text nach "::"): %, CR und LF kodiert.</summary>
    class function GithubData(const AText: string): string; static;
    /// <summary>Wert einer Eigenschaft eines Workflow-Befehls: wie GithubData, dazu ":" und ",".</summary>
    class function GithubProperty(const AText: string): string; static;
    /// <summary>Pfad mit "/" relativ zu ASourceRoot; außerhalb der Wurzel oder ohne sie ACheckedFile.Path.</summary>
    class function RelativePath(const ACheckedFile: TCheckedFile; const ASourceRoot: string): string; static;
    class function RenderGithub(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string; static;
    /// <summary>Markdown für $GITHUB_STEP_SUMMARY. ALinkBase: Anfang der Links auf Dateien mit "/" am Ende (etwa
    /// https://github.com/o/r/blob/&lt;sha&gt;/); '' = Stellen ohne Link.</summary>
    class function GithubSummary(const AFiles: TArray<TCheckedFile>;
      const ASourceRoot, ALinkBase: string): string; static;
    class function RenderGitlab(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string; static;
    class function RenderCheckstyle(const AFiles: TArray<TCheckedFile>; const ASourceRoot: string): string; static;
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
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Product.Version,
  Atlas.Common.Localization.Texts;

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

/// <summary>FNV-1a über UTF-16-Zeichen, 32 Bit, als Hex (wie die Fingerabdrücke der Baseline).</summary>
function Fnv1a(const AText: string): string;
var
  mHash: Cardinal;
  C: Char;
begin
  mHash := 2166136261;
  for C in AText do
  begin
    mHash := mHash xor Ord(C);
    mHash := Cardinal(UInt64(mHash) * 16777619);
  end;
  Result := LowerCase(IntToHex(mHash, 8));
end;

{ TCiOutput }

class function TCiOutput.GithubData(const AText: string): string;
begin
  Result := StringReplace(AText, '%', '%25', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '%0D', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '%0A', [rfReplaceAll]);
end;

class function TCiOutput.GithubProperty(const AText: string): string;
begin
  Result := GithubData(AText);
  Result := StringReplace(Result, ':', '%3A', [rfReplaceAll]);
  Result := StringReplace(Result, ',', '%2C', [rfReplaceAll]);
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
  if (mRoot <> '') and (Length(mPath) > Length(mRoot)) and SameText(Copy(mPath, 1, Length(mRoot)), mRoot) then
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
  Result := StringReplace(AText, #13#10, ' ', [rfReplaceAll]);
  Result := StringReplace(Result, #13, ' ', [rfReplaceAll]);
  Result := StringReplace(Result, #10, ' ', [rfReplaceAll]);
  Result := StringReplace(Result, '|', '\|', [rfReplaceAll]);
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
  end;
end;

function TRuleCounts.Total: Integer;
begin
  Result := Errors + Warnings + Infos + Hints;
end;

class function TCiOutput.GithubSummary(const AFiles: TArray<TCheckedFile>;
  const ASourceRoot, ALinkBase: string): string;
var
  mBuilder: TStringBuilder;
  mCounts: TDictionary<string, TRuleCounts>;
  mRuleCounts: TRuleCounts;
  mRules: TArray<string>;
  mRule, mPath, mPlace: string;
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mTotal, mFilesWithFindings, mRows: Integer;
begin
  mCounts := TDictionary<string, TRuleCounts>.Create;
  mBuilder := TStringBuilder.Create;
  try
    mTotal := 0;
    mFilesWithFindings := 0;
    for mCheckedFile in AFiles do
    begin
      if Length(mCheckedFile.Findings) > 0 then
      begin
        Inc(mFilesWithFindings);
      end;
      for mFinding in mCheckedFile.Findings do
      begin
        Inc(mTotal);
        if not mCounts.TryGetValue(mFinding.RuleId, mRuleCounts) then
        begin
          mRuleCounts := Default(TRuleCounts);
        end;
        mRuleCounts.Add(mFinding.Severity);
        mCounts.AddOrSetValue(mFinding.RuleId, mRuleCounts);
      end;
    end;
    mBuilder.Append(cTexts[TCiText.Title].Fmt([mTotal, mFilesWithFindings, Length(AFiles)])).Append(sLineBreak);
    mBuilder.Append(sLineBreak);
    if mTotal = 0 then
    begin
      mBuilder.Append(cTexts[TCiText.None].Text).Append(sLineBreak);
      Exit(mBuilder.ToString);
    end;
    mBuilder.Append(cTexts[TCiText.RuleHeader].Text).Append(sLineBreak);
    mBuilder.Append('|---|---:|---:|---:|---:|---:|').Append(sLineBreak);
    mRules := mCounts.Keys.ToArray;
    TArray.Sort<string>(mRules, TComparer<string>.Default);
    for mRule in mRules do
    begin
      mRuleCounts := mCounts[mRule];
      mBuilder.Append(Format('| `%s` | %d | %d | %d | %d | %d |', [MarkdownCell(mRule), mRuleCounts.Errors,
        mRuleCounts.Warnings, mRuleCounts.Infos, mRuleCounts.Hints, mRuleCounts.Total])).Append(sLineBreak);
    end;
    mBuilder.Append(sLineBreak);
    mBuilder.Append(cTexts[TCiText.TableHeader].Text).Append(sLineBreak);
    mBuilder.Append('|---|---|---|---|').Append(sLineBreak);
    mRows := 0;
    for mCheckedFile in AFiles do
    begin
      mPath := RelativePath(mCheckedFile, ASourceRoot);
      for mFinding in mCheckedFile.Findings do
      begin
        if mRows = cSummaryRows then
        begin
          Break;
        end;
        Inc(mRows);
        mPlace := MarkdownCell(mPath + ':' + IntToStr(LineOf(mFinding)));
        if ALinkBase <> '' then
        begin
          mPlace := '[' + mPlace + '](' + ALinkBase + MarkdownCell(mPath) + '#L' + IntToStr(LineOf(mFinding)) + ')';
        end;
        mBuilder.Append('| ').Append(mPlace).Append(' | ');
        mBuilder.Append(TFindingsOutput.SeverityName(mFinding.Severity)).Append(' | `');
        mBuilder.Append(MarkdownCell(mFinding.RuleId)).Append('` | ');
        mBuilder.Append(MarkdownCell(mFinding.Message)).Append(' |').Append(sLineBreak);
      end;
    end;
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
    Occurrence(Fnv1a(LowerCase(APath)) + '-' + ABaseKey)));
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
        Append(mPath, mFinding, Fnv1a(LowerCase(mFinding.RuleId) + #0 + IntToStr(LineOf(mFinding)) + #0 +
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
      if Length(mCheckedFile.Findings) = 0 then
      begin
        mBuilder.Append('/>').Append(sLineBreak);
        Continue;
      end;
      mBuilder.Append('>').Append(sLineBreak);
      for mFinding in mCheckedFile.Findings do
      begin
        mBuilder.Append(Format('    <error line="%d" column="%d" severity="%s" message="%s" source="atlas.%s"/>',
          [LineOf(mFinding), ColumnOf(mFinding), CheckstyleSeverity(mFinding.Severity), XmlText(mFinding.Message),
          XmlText(mFinding.RuleId)])).Append(sLineBreak);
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

class function TCiOutput.RenderJunit(const AFiles: TArray<TCheckedFile>; AFailOn: TFailOn;
  const ASourceRoot: string): string;
var
  mBuilder: TStringBuilder;
  mSuites: TObjectDictionary<string, TList<TJunitFailure>>;
  mClean: TList<string>;
  mCheckedFile: TCheckedFile;
  mFinding: TRuleFinding;
  mFailure: TJunitFailure;
  mList: TList<TJunitFailure>;
  mRules: TArray<string>;
  mRule, mPath: string;
  mFailures: Integer;
  mFileFails: Boolean;
begin
  mSuites := TObjectDictionary<string, TList<TJunitFailure>>.Create([doOwnsValues]);
  mClean := TList<string>.Create;
  mBuilder := TStringBuilder.Create;
  try
    mFailures := 0;
    for mCheckedFile in AFiles do
    begin
      mPath := RelativePath(mCheckedFile, ASourceRoot);
      mFileFails := False;
      for mFinding in mCheckedFile.Findings do
      begin
        if not Fails(mFinding, AFailOn) then
        begin
          Continue;
        end;
        mFileFails := True;
        Inc(mFailures);
        if not mSuites.TryGetValue(mFinding.RuleId, mList) then
        begin
          mList := TList<TJunitFailure>.Create;
          mSuites.Add(mFinding.RuleId, mList);
        end;
        mFailure.Path := mPath;
        mFailure.Finding := mFinding;
        mList.Add(mFailure);
      end;
      if not mFileFails then
      begin
        mClean.Add(mPath);
      end;
    end;
    mBuilder.Append(cXmlHeader).Append(sLineBreak);
    mBuilder.Append(Format('<testsuites name="Atlas" tests="%d" failures="%d">',
      [mFailures + mClean.Count, mFailures])).Append(sLineBreak);
    mRules := mSuites.Keys.ToArray;
    TArray.Sort<string>(mRules, TComparer<string>.Default);
    for mRule in mRules do
    begin
      mList := mSuites[mRule];
      mBuilder.Append(Format('  <testsuite name="%s" tests="%d" failures="%d">',
        [XmlText(mRule), mList.Count, mList.Count])).Append(sLineBreak);
      for mFailure in mList do
      begin
        mBuilder.Append(JunitCase(mFailure)).Append(sLineBreak);
      end;
      mBuilder.Append('  </testsuite>').Append(sLineBreak);
    end;
    if mClean.Count > 0 then
    begin
      mBuilder.Append(Format('  <testsuite name="%s" tests="%d" failures="0">', [cFilesSuite, mClean.Count]));
      mBuilder.Append(sLineBreak);
      for mPath in mClean do
      begin
        mBuilder.Append(Format('    <testcase name="%s" classname="%s" file="%s"/>',
          [XmlText(mPath), cFilesSuite, XmlText(mPath)])).Append(sLineBreak);
      end;
      mBuilder.Append('  </testsuite>').Append(sLineBreak);
    end;
    mBuilder.Append('</testsuites>').Append(sLineBreak);
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
    mClean.Free;
    mSuites.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Findings.Output.Ci', cTexts);

end.
