unit Atlas.VersionControl.Repository.TestSupport;

// Gemeinsame Hilfen der Tests der Versionsverwaltung: aufgezeichnete Ausgaben von git und svn und Pfade.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit;

const
  cHash1 = '1979e3d795214220705682d5b0b63c8f3b7e66d7';
  cHash2 = '35b70b0b58543816b60892fa1b872449fdc3886b';
  /// <summary>Optionen, die jedem Aufruf von git vorangehen, ohne und mit Server.</summary>
  cGitPrefix = '--no-optional-locks -c core.quotepath=off -c color.ui=false -c log.showSignature=false ' +
    '-c i18n.logOutputEncoding=UTF-8 ';
  cGitRemotePrefix = '--no-optional-locks -c core.quotepath=off -c color.ui=false -c credential.interactive=never ' +
    '-c core.askPass= ';
  // Aufgezeichnet mit git 2.43: log --all --fixed-strings --regexp-ignore-case --grep=atl-12
  // --format=%x1e%H%x00%ct%x00%an%x00%B --name-status -z --no-renames (neuester zuerst).
  cGitHistorySample =
    #$1E'28358feaf94440dbfe2fcc3aa2cb742e2d972f37'#0'1761603600'#0'Marco B'#0'ATL-12: weiter'#10#0#10 +
    'M'#0'A.pas'#0'A'#0'Neu.pas'#0'D'#0'src/B.pas'#0 +
    #$1E'7637c6cf53522335c876c98aef9a32861d4dc147'#0'1761600000'#0'Marco B'#0'ATL-12 Erster Stand'#10#10 +
    'Zweite Zeile'#10#0#10'A'#0'A.pas'#0'A'#0'src/B.pas'#0;

type
  /// <summary>Prozessläufer-Ersatz: antwortet nach einem Teil der Befehlszeile ohne cGitPrefix (erster passender
  /// Eintrag), sonst leer mit Exit-Code 0.</summary>
  TVcsPartRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FCalls: TArray<string>;
    FInputs: TArray<string>;
    FParts: TArray<string>;
    FAnswers: TArray<TBytes>;
    FExitCodes: TArray<Integer>;
    FErrors: TArray<string>;
    procedure Add(const APart: string; const ABytes: TBytes; AExitCode: Integer);
  public
    /// <summary>Ausgabe AText (UTF-8) für Befehlszeilen, die APart enthalten.</summary>
    procedure Answer(const APart, AText: string); overload;
    /// <summary>Ausgabe ABytes für Befehlszeilen, die APart enthalten.</summary>
    procedure Answer(const APart: string; const ABytes: TBytes); overload;
    /// <summary>Exit-Code 1 für Befehlszeilen, die APart enthalten.</summary>
    procedure Fail(const APart: string);
    /// <summary>Wie Fail mit der Fehlermeldung AError.</summary>
    procedure FailWith(const APart, AError: string);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <summary>Befehlszeilen in der Reihenfolge der Aufrufe.</summary>
    property Calls: TArray<string> read FCalls;
    /// <summary>Je Aufruf der Inhalt der Datei im letzten Argument (UTF-8), '' ohne Datei.</summary>
    property Inputs: TArray<string> read FInputs;
  end;

  /// <summary>Antwortet je Unterbefehl (erstes Argument, das nicht mit "-" beginnt und nicht auf -c folgt); eine
  /// Antwort für „Unterbefehl Ziel“ (letztes Argument ohne "-") gilt vor der für den Unterbefehl allein.</summary>
  TFakeRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    Calls: TArray<string>;
    WorkingDirs: TArray<string>;
    /// <summary>Programm und Zeitlimit je Aufruf (#1290).</summary>
    Executables: TArray<string>;
    Timeouts: TArray<Cardinal>;
    Commands: TArray<string>;
    Answers: TArray<string>;
    ExitCode: Integer;
    Outcome: TAtlasVcsOutcome;
    /// <summary>stderr jeder Antwort (#1287).</summary>
    ErrorText: string;
    /// <summary>Befehle, die scheitern, und ihr Ergebnis (#2586).</summary>
    FailCommands: TArray<string>;
    FailOutcomes: TArray<TAtlasVcsOutcome>;
    procedure Answer(const ACommand, AText: string);
    /// <summary>ACommand ("push" oder mit Ziel "branch feature/x") endet mit AOutcome statt einer Antwort.</summary>
    procedure Fail(const ACommand: string; AOutcome: TAtlasVcsOutcome);
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  /// <summary>Reicht an echtes git weiter und zählt; mit Eingabe, wenn der innere Läufer sie kennt.</summary>
  TVcsCountingRunner = class(TInterfacedObject, IAtlasVcsRunner, IAtlasVcsInputRunner)
  private
    FInner: IAtlasVcsRunner;
    FCalls: Integer;
    FFailPart: string;
    /// <summary>AResult, gescheitert, wenn AArguments FailPart enthalten.</summary>
    function Checked(const AArguments: TArray<string>; const AResult: TAtlasVcsRunResult): TAtlasVcsRunResult;
  public
    /// <summary>Zählt die Aufrufe an AInner.</summary>
    constructor Create(const AInner: IAtlasVcsRunner);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <inheritdoc/>
    function RunWithInput(const AExecutable: string; const AArguments: TArray<string>; const AInput: TBytes;
      const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <summary>Aufrufe bisher.</summary>
    property Calls: Integer read FCalls;
    /// <summary>Aufrufe mit diesem Teil in der Befehlszeile scheitern; '' keiner.</summary>
    property FailPart: string read FFailPart write FFailPart;
  end;

/// <summary>Wurzel der Arbeitskopie für die Plattform.</summary>
function Root: string;

/// <summary>Voller Pfad zu ARelative unter Root.</summary>
function Under(const ARelative: string): string;

/// <summary>Aufgezeichnete Ausgabe von git status --porcelain=v2.</summary>
function GitStatusSample: string;

const
  cSvnInfoSample =
    '<?xml version="1.0" encoding="UTF-8"?>'#10 +
    '<info>'#10 +
    '<entry'#10 +
    '   kind="dir"'#10 +
    '   path="."'#10 +
    '   revision="42">'#10 +
    '<url>https://svn.example.org/repo/projekt/branches/release-2</url>'#10 +
    '<relative-url>^/projekt/branches/release-2</relative-url>'#10 +
    '<repository>'#10 +
    '<root>https://svn.example.org/repo</root>'#10 +
    '<uuid>0c8d5a9e-3f1b-4e7a-9b2c-7d6e5f4a3b2c</uuid>'#10 +
    '</repository>'#10 +
    '<wc-info>'#10 +
    '<wcroot-abspath>C:/Projekte/Kunde</wcroot-abspath>'#10 +
    '<schedule>normal</schedule>'#10 +
    '<depth>infinity</depth>'#10 +
    '</wc-info>'#10 +
    '<commit'#10 +
    '   revision="40">'#10 +
    '<author>marco</author>'#10 +
    '<date>2026-10-01T08:00:00.000000Z</date>'#10 +
    '</commit>'#10 +
    '</entry>'#10 +
    '</info>'#10;

  cSvnStatusSample =
    '<?xml version="1.0" encoding="UTF-8"?>'#10 +
    '<status>'#10 +
    '<target'#10 +
    '   path=".">'#10 +
    '<entry'#10 +
    '   path="src\Main.pas">'#10 +
    '<wc-status'#10 +
    '   props="none"'#10 +
    '   item="modified"'#10 +
    '   revision="42">'#10 +
    '<commit'#10 +
    '   revision="40">'#10 +
    '<author>marco</author>'#10 +
    '<date>2026-10-01T08:00:00.000000Z</date>'#10 +
    '</commit>'#10 +
    '</wc-status>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   path="src\Neu &amp; Alt.pas">'#10 +
    '<wc-status'#10 +
    '   props="none"'#10 +
    '   item="added"'#10 +
    '   revision="-1">'#10 +
    '</wc-status>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   path="notizen.txt">'#10 +
    '<wc-status'#10 +
    '   props="none"'#10 +
    '   item="unversioned">'#10 +
    '</wc-status>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   path="build">'#10 +
    '<wc-status'#10 +
    '   props="none"'#10 +
    '   item="ignored">'#10 +
    '</wc-status>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   path="res\Logo.png">'#10 +
    '<wc-status'#10 +
    '   props="modified"'#10 +
    '   item="normal"'#10 +
    '   revision="42">'#10 +
    '</wc-status>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   path="alt.pas">'#10 +
    '<wc-status'#10 +
    '   props="none"'#10 +
    '   item="deleted"'#10 +
    '   revision="42"/>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   path="weg.pas">'#10 +
    '<wc-status'#10 +
    '   props="none"'#10 +
    '   item="missing"'#10 +
    '   revision="42"/>'#10 +
    '</entry>'#10 +
    '</target>'#10 +
    '</status>'#10;

  cSvnBlameSample =
    '<?xml version="1.0" encoding="UTF-8"?>'#10 +
    '<blame>'#10 +
    '<target'#10 +
    '   path="src\Main.pas">'#10 +
    '<entry'#10 +
    '   line-number="1">'#10 +
    '<commit'#10 +
    '   revision="12">'#10 +
    '<author>marco</author>'#10 +
    '<date>2026-09-01T10:00:00.250000Z</date>'#10 +
    '</commit>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   line-number="2">'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   line-number="3">'#10 +
    '<commit'#10 +
    '   revision="40">'#10 +
    '<author>j&#252;rgen</author>'#10 +
    '<date>2026-10-01T08:00:00.000000Z</date>'#10 +
    '</commit>'#10 +
    '</entry>'#10 +
    '</target>'#10 +
    '</blame>'#10;
  cSvnLogSample =
    '<?xml version="1.0" encoding="UTF-8"?>'#10 +
    '<log>'#10 +
    '<logentry'#10 +
    '   revision="57">'#10 +
    '<author>marco</author>'#10 +
    '<date>2026-10-27T21:20:00.000000Z</date>'#10 +
    '<paths>'#10 +
    '<path'#10 +
    '   action="M"'#10 +
    '   kind="file"'#10 +
    '   prop-mods="false"'#10 +
    '   text-mods="true">/projekt/branches/ATL-12-tracker/src/Main.pas</path>'#10 +
    '<path'#10 +
    '   action="A"'#10 +
    '   kind="dir">/projekt/branches/ATL-12-tracker/neu</path>'#10 +
    '<path'#10 +
    '   action="D"'#10 +
    '   kind="file">/anderes/trunk/X.pas</path>'#10 +
    '</paths>'#10 +
    '<msg>ATL-12 Tracker &amp; Plugin'#10'Zweite Zeile</msg>'#10 +
    '</logentry>'#10 +
    '<logentry'#10 +
    '   revision="50">'#10 +
    '<author>anna</author>'#10 +
    '<date>2026-10-20T08:00:00.000000Z</date>'#10 +
    '<paths>'#10 +
    '<path'#10 +
    '   action="A"'#10 +
    '   kind="file">/projekt/trunk/src/Neu.pas</path>'#10 +
    '</paths>'#10 +
    '<msg>ATL-12 Anfang</msg>'#10 +
    '</logentry>'#10 +
    '</log>'#10;

  cSvnListSample =
    '<?xml version="1.0" encoding="UTF-8"?>'#10 +
    '<lists>'#10 +
    '<list'#10 +
    '   path="https://svn.example.org/repo/branches">'#10 +
    '<entry'#10 +
    '   kind="dir">'#10 +
    '<name>ATL-12-tracker</name>'#10 +
    '<commit'#10 +
    '   revision="57">'#10 +
    '<author>marco</author>'#10 +
    '<date>2026-10-27T21:20:00.000000Z</date>'#10 +
    '</commit>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   kind="file">'#10 +
    '<name>liesmich.txt</name>'#10 +
    '<size>4</size>'#10 +
    '<commit'#10 +
    '   revision="3">'#10 +
    '<author>marco</author>'#10 +
    '<date>2026-01-01T00:00:00.000000Z</date>'#10 +
    '</commit>'#10 +
    '</entry>'#10 +
    '<entry'#10 +
    '   kind="dir">'#10 +
    '<name>release-2</name>'#10 +
    '<commit'#10 +
    '   revision="40">'#10 +
    '<author>marco</author>'#10 +
    '<date>2026-10-01T08:00:00.000000Z</date>'#10 +
    '</commit>'#10 +
    '</entry>'#10 +
    '</list>'#10 +
    '</lists>'#10;

/// <summary>AText als UTF-8 ohne BOM.</summary>
function Utf8Bytes(const AText: string): TBytes;
/// <summary>Nimmt das Verteilen auf Commits über ASplit zurück und erwartet vorher und dabei AProblem
/// (#2589).</summary>
procedure ExpectSplitUndo(const ASplit: IAtlasVcsCommitSplit; AProblem: TAtlasVcsSplitProblem);

implementation

uses
  System.IOUtils,
  Atlas.Tests.Files;

function Utf8Bytes(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

procedure ExpectSplitUndo(const ASplit: IAtlasVcsCommitSplit; AProblem: TAtlasVcsSplitProblem);
var
  mState: TAtlasVcsSplitProblem;
  mResult: TAtlasVcsSplitResult;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, ASplit.UndoState(mState));
  Assert.AreEqual<TAtlasVcsSplitProblem>(AProblem, mState);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, ASplit.Undo(mResult));
  // Ein abgebrochener Lauf lässt sich zurücknehmen wie ein fertiger.
  if mState = TAtlasVcsSplitProblem.Interrupted then
  begin
    mState := TAtlasVcsSplitProblem.None;
  end;
  Assert.AreEqual<TAtlasVcsSplitProblem>(mState, mResult.Problem, mResult.Details);
end;

{ TFakeRunner }

procedure TFakeRunner.Answer(const ACommand, AText: string);
begin
  Commands := Commands + [ACommand];
  Answers := Answers + [AText];
end;

procedure TFakeRunner.Fail(const ACommand: string; AOutcome: TAtlasVcsOutcome);
begin
  FailCommands := FailCommands + [ACommand];
  FailOutcomes := FailOutcomes + [AOutcome];
end;

/// <summary>Unterbefehl aus AArguments: das erste Argument ohne "-", das nicht auf -c folgt; '' ohne.</summary>
function CommandOf(const AArguments: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := 0;
  while (mIndex <= High(AArguments)) and (Result = '') do
  begin
    if AArguments[mIndex] = '-c' then
    begin
      Inc(mIndex);
    end
    else if Copy(AArguments[mIndex], 1, 1) <> '-' then
    begin
      Result := AArguments[mIndex];
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Ziel aus AArguments: das letzte Argument ohne "-"; '' ohne.</summary>
function TargetOf(const AArguments: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := High(AArguments) downto 0 do
  begin
    if Copy(AArguments[mIndex], 1, 1) <> '-' then
    begin
      Exit(AArguments[mIndex]);
    end;
  end;
end;

function TFakeRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mIndex: Integer;
  mCommand, mWithTarget, mName: string;
begin
  Calls := Calls + [string.Join(' ', AArguments)];
  WorkingDirs := WorkingDirs + [AWorkingDir];
  Executables := Executables + [AExecutable];
  Timeouts := Timeouts + [ATimeoutMs];
  mCommand := CommandOf(AArguments);
  mWithTarget := mCommand + ' ' + TargetOf(AArguments);
  Result := TAtlasVcsRunResult.Make(Outcome, ExitCode, nil);
  Result.ErrorText := ErrorText;
  // Die Antwort mit Ziel gilt vor der für den Unterbefehl allein.
  for mName in TArray<string>.Create(mCommand, mWithTarget) do
  begin
    for mIndex := 0 to High(Commands) do
    begin
      if Commands[mIndex] = mName then
      begin
        Result.Output := Utf8Bytes(Answers[mIndex]);
      end;
    end;
  end;
  for mIndex := 0 to High(FailCommands) do
  begin
    if (FailCommands[mIndex] = mCommand) or (FailCommands[mIndex] = mWithTarget) then
    begin
      Result := TAtlasVcsRunResult.Make(FailOutcomes[mIndex], 1, nil);
    end;
  end;
end;

{ TVcsCountingRunner }

constructor TVcsCountingRunner.Create(const AInner: IAtlasVcsRunner);
begin
  inherited Create;
  FInner := AInner;
end;

function TVcsCountingRunner.Checked(const AArguments: TArray<string>;
  const AResult: TAtlasVcsRunResult): TAtlasVcsRunResult;
begin
  Inc(FCalls);
  Result := AResult;
  if (FFailPart <> '') and string.Join(' ', AArguments).Contains(FFailPart) then
  begin
    Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Failed, 1, nil);
  end;
end;

function TVcsCountingRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Checked(AArguments, FInner.Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs));
end;

function TVcsCountingRunner.RunWithInput(const AExecutable: string; const AArguments: TArray<string>;
  const AInput: TBytes; const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Checked(AArguments, (FInner as IAtlasVcsInputRunner).RunWithInput(AExecutable, AArguments, AInput,
    AWorkingDir, ATimeoutMs));
end;

{ TVcsPartRunner }

procedure TVcsPartRunner.Add(const APart: string; const ABytes: TBytes; AExitCode: Integer);
begin
  FParts := FParts + [APart];
  SetLength(FAnswers, Length(FAnswers) + 1);
  FAnswers[High(FAnswers)] := ABytes;
  FExitCodes := FExitCodes + [AExitCode];
  FErrors := FErrors + TArray<string>.Create('');
end;

procedure TVcsPartRunner.Answer(const APart, AText: string);
begin
  Add(APart, TEncoding.UTF8.GetBytes(AText), 0);
end;

procedure TVcsPartRunner.Answer(const APart: string; const ABytes: TBytes);
begin
  Add(APart, ABytes, 0);
end;

procedure TVcsPartRunner.FailWith(const APart, AError: string);
begin
  Fail(APart);
  FErrors[High(FErrors)] := AError;
end;

procedure TVcsPartRunner.Fail(const APart: string);
begin
  Add(APart, nil, 1);
end;

function TVcsPartRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mIndex: Integer;
  mLine, mCommand, mInput: string;
begin
  mLine := string.Join(' ', AArguments);
  mInput := '';
  if (Length(AArguments) > 0) and FileExists(AArguments[High(AArguments)]) then
  begin
    mInput := TEncoding.UTF8.GetString(TFile.ReadAllBytes(AArguments[High(AArguments)]));
  end;
  // Die festen Optionen enthalten „show“ und „log“.
  mCommand := StringReplace(mLine, cGitPrefix, '', []);
  FCalls := FCalls + [mLine];
  FInputs := FInputs + [mInput];
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, nil);
  for mIndex := 0 to High(FParts) do
  begin
    if Pos(FParts[mIndex], mCommand) > 0 then
    begin
      Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, FExitCodes[mIndex], FAnswers[mIndex]);
      Result.ErrorText := FErrors[mIndex];
      Break;
    end;
  end;
end;

function Root: string;
begin
  Result := TTestData.ProjectRoot('Kunde');
end;

function Under(const ARelative: string): string;
begin
  Result := Root + PathDelim + StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]);
end;

function GitStatusSample: string;
begin
  // Aufgezeichnet mit git 2.43: "git status --porcelain=v2 --branch -z --untracked-files=all" nach
  // git mv B.pas C.pas, Änderung an A.pas, gelöschter Datei mit Umlaut und Leerzeichen und zwei neuen Dateien.
  Result :=
    '# branch.oid ' + cHash1 + #0 +
    '# branch.head main' + #0 +
    '1 .M N... 100644 100644 100644 ' + cHash2 + ' ' + cHash2 + ' A.pas' + #0 +
    '2 R. N... 100644 100644 100644 587be6b4c3f93f93c489c0111bba5596147a26cb ' +
    '587be6b4c3f93f93c489c0111bba5596147a26cb R100 C.pas' + #0 + 'B.pas' + #0 +
    '1 .D N... 100644 100644 000000 975fbec8256d3e8a3797e7a3611380f27c49f4ac ' +
    '975fbec8256d3e8a3797e7a3611380f27c49f4ac ' + #$00DC + ' m.pas' + #0 +
    '? Neu.pas' + #0 +
    '? sub/Q.pas' + #0;
end;

end.
