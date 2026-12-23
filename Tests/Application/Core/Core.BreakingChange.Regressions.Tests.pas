/// <summary>Weitere Tests von Core.BreakingChange: Formulare, Kodierung, doppelt genannte Dateien und Höchstzahl der
/// Läufe.</summary>
/// <remarks>
/// git ist nachgestellt, das Repository liegt im Temp-Ordner; ob ein Lauf rot ist, bestimmt jeder Test an der
/// Arbeitskopie.</remarks>
unit Core.BreakingChange.Regressions.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Tests.FakeWorktreeGit,
  Core.BreakingChange;

type
  /// <summary>Tests der Suche nach der verursachenden Änderung mit nachgestelltem git.</summary>
  [TestFixture]
  TBreakingChangeRegressionTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TTextLanguage;
    /// <summary>Repository mit nachgestelltem git.</summary>
    FGit: TFakeWorktreeGit;
    /// <summary>Dateien, die den Test erreichen; nil = ohne Vorauswahl.</summary>
    FReachable: TArray<string>;
    /// <summary>Wurzel, die die Vorauswahl bekam.</summary>
    FRoot: string;
    /// <summary>Zugänge der Suche; ARed sagt je Lauf, ob der Test rot ist.</summary>
    function Host(const ARed: TFunc<Boolean>): TBreakingChangeHost;
    /// <summary>Suche mit höchstens AMaxRuns Läufen (0 = ohne Grenze).</summary>
    function Search(const ARed: TFunc<Boolean>; AMaxRuns: Integer): TBreakingChangeReport;
    /// <summary>Rot, solange die Datei APath der Arbeitskopie AText enthält.</summary>
    function RedWith(const APath, AText: string): TFunc<Boolean>;
    /// <summary>Rot, solange die Datei A.pas der Arbeitskopie kein BOM hat.</summary>
    function RedWithoutBom: TFunc<Boolean>;
  public
    /// <summary>Deutsche Texte, leeres Repository.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht das Repository und stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Formular ist ein Block, der Bericht zeigt aber nur seine geänderten Stellen mit ihrer
    /// Zeile.</summary>
    [Test]
    procedure FormShowsChangedPlaces;
    /// <summary>Ein Formular bringt keine unbeteiligten Units in die Ursache.</summary>
    [Test]
    procedure FormLeavesOthersOut;
    /// <summary>Hat sich mit dem Text auch das BOM geändert und ist nur sein Fehlen rot, ist es die Ursache, kein
    /// Textblock.</summary>
    [Test]
    procedure ChangedEncodingIsTheCause;
    /// <summary>Ebenso geänderte Zeilenenden.</summary>
    [Test]
    procedure ChangedLineBreaksAreTheCause;
    /// <summary>Ist ein Textblock die Ursache, nennt der Bericht das ebenfalls geänderte Format nicht.</summary>
    [Test]
    procedure TextCauseLeavesFormatOut;
    /// <summary>Braucht der neue Text die neue Kodierung, bleibt es beim Hinweis, dass auch sie die Ursache sein
    /// kann.</summary>
    [Test]
    procedure NeededEncodingIsOnlyMentioned;
    /// <summary>Eine Datei, an der sich nur das BOM geändert hat, nennt altes und neues Format.</summary>
    [Test]
    procedure FormatAloneNamesBothFormats;
    /// <summary>Machen erst eine Zeile und das Format zusammen den Test rot, nennt der Bericht beide.</summary>
    [Test]
    procedure LineAndFormatCauseTogether;
    /// <summary>Umlaute in einer bisher reinen ASCII-Datei sind keine andere Kodierung.</summary>
    [Test]
    procedure FirstUmlautIsNoFormatChange;
    /// <summary>Eine Datei, die aus dem Index entfernt und noch da ist, nennt git zweimal; sie zählt einmal.</summary>
    [Test]
    procedure UntrackedAgainCountsOnce;
    /// <summary>Der Bericht sagt, dass es eine zweite unabhängige Ursache geben kann.</summary>
    [Test]
    procedure FoundMentionsOtherCauses;
    /// <summary>Nach einer zu engen Vorauswahl zählen übernommene Ergebnisse nicht als Läufe.</summary>
    [Test]
    procedure ReusedResultsAreNoRuns;
    /// <summary>Hinter einer Verknüpfung bekommt die Vorauswahl die Wurzel in der Schreibweise der Anfrage.</summary>
    [Test]
    procedure LinkedFolderReachesPreselection;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Tests.FakeGit,
  Core.BreakingChange.Blocks,
  Core.BreakingChange.Search,
  Core.GitCall;

const
  /// <summary>Unit mit zwei getrennten Änderungen: der alte Text.</summary>
  cOldUnit = 'unit A;'#10'a := 1;'#10'// ä'#10'x'#10'x'#10'b := 2;'#10'end.'#10;
  /// <summary>Unit mit zwei getrennten Änderungen: der neue Text.</summary>
  cNewUnit = 'unit A;'#10'a := 10;'#10'// ä'#10'x'#10'x'#10'b := 20;'#10'end.'#10;
  /// <summary>Teil des Hinweises auf eine zweite Ursache; ohne Umlaut, weil das JSON ihn maskiert.</summary>
  cOtherCause = 'gibt es eine weitere';
  /// <summary>Anfang der Zeile eines Formatblocks.</summary>
  cFormatCause = 'Kodierung, BOM oder Zeilenenden geändert: ';
  /// <summary>Anfang des Hinweises zur geänderten Kodierung.</summary>
  cFormatHint = 'In A.pas haben sich auch Kodierung, BOM oder Zeilenenden geändert';

{ TBreakingChangeRegressionTests }

procedure TBreakingChangeRegressionTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  FGit := TFakeWorktreeGit.Create;
  FReachable := nil;
  FRoot := '';
end;

procedure TBreakingChangeRegressionTests.TearDown;
begin
  FreeAndNil(FGit);
  FReachable := nil;
  FRoot := '';
  TAtlasLocale.Use(FLanguage);
end;

function TBreakingChangeRegressionTests.RedWith(const APath, AText: string): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := FGit.Copied(APath).Contains(AText);
    end;
end;

function TBreakingChangeRegressionTests.Host(const ARed: TFunc<Boolean>): TBreakingChangeHost;
var
  mRed: TFunc<Boolean>;
begin
  mRed := ARed;
  Result := Default(TBreakingChangeHost);
  Result.Git := FGit.Git();
  Result.Worktree :=
    function: string
    begin
      Result := FGit.Worktree;
    end;
  Result.Reachable :=
    function(const ARoot: string; const AFiles: TArray<TBreakingChangeFile>;
      const ABlocks: TArray<TBreakingChangeBlock>; const ATests: TArray<string>;
      const ACancelled: TFunc<Boolean>): TArray<string>
    begin
      FRoot := ARoot;
      Result := FReachable;
    end;
  Result.Probe :=
    function(const AState: TBreakingChangeState; out ADetail: string): TBreakingChangeOutcome
    begin
      ADetail := '';
      Result := TBreakingChangeOutcome.Green;
      if mRed() then
      begin
        Result := TBreakingChangeOutcome.Red;
      end;
    end;
end;

function TBreakingChangeRegressionTests.Search(const ARed: TFunc<Boolean>; AMaxRuns: Integer): TBreakingChangeReport;
var
  mRequest: TBreakingChangeRequest;
begin
  mRequest := Default(TBreakingChangeRequest);
  mRequest.Folder := FGit.Repo;
  mRequest.Tests := ['A.B.C'];
  mRequest.MaxRuns := AMaxRuns;
  Result := TBreakingChanges.Run(mRequest, Host(ARed));
end;

/// <summary>Formular mit 41 Zeilen; AText steht in den Zeilen 10 und 30.</summary>
function FormText(const AText: string): string;
var
  mLines: TStringList;
  mIndex: Integer;
begin
  mLines := TStringList.Create;
  try
    mLines.LineBreak := #10;
    mLines.Add('object Main: TMain');
    for mIndex := 2 to 40 do
    begin
      mLines.Add('  P' + IntToStr(mIndex) + ' = 1');
    end;
    mLines[9] := '  Hint = ''' + AText + '''';
    mLines[29] := '  Caption = ''' + AText + '''';
    mLines.Add('end');
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

procedure TBreakingChangeRegressionTests.FormShowsChangedPlaces;
var
  mReport: TBreakingChangeReport;
  mText: string;
begin
  FGit.Change('Main.dfm', FormText('Alt'), FormText('Neu'));
  mReport := Search(RedWith('Main.dfm', 'Neu'), 0);
  mText := TBreakingChanges.Text(mReport).Replace(#13, '');
  Assert.AreEqual(1, mReport.Blocks);
  Assert.AreEqual(2, Integer(Length(mReport.Places)));
  Assert.IsFalse(mReport.Places[1].Whole);
  Assert.Contains(mText, 'Ursache (Blöcke: 1, ');
  Assert.Contains(mText, '  Main.dfm:10'#10'  -   Hint = ''Alt'''#10'  +   Hint = ''Neu''');
  Assert.Contains(mText, '  Main.dfm:30'#10'  -   Caption = ''Alt'''#10'  +   Caption = ''Neu''');
  Assert.DoesNotContain(mText, 'P11');
  Assert.Contains(TBreakingChanges.Json(mReport), '"causeBlocks":1');
end;

procedure TBreakingChangeRegressionTests.FormLeavesOthersOut;
var
  mReport: TBreakingChangeReport;
begin
  FGit.Change('Main.dfm', 'object M: TM'#10'  Left = 0'#10'  Tag = 1'#10'end'#10,
    'object M: TM'#10'  Left = 0'#10'  Tag = 2'#10'end'#10);
  FGit.Change('A.pas', 'unit A;'#10'x := 1;'#10'end.'#10, 'unit A;'#10'x := R.Left;'#10'end.'#10);
  FGit.Change('Z.pas', 'unit Z;'#10'z := 1;'#10'end.'#10, 'unit Z;'#10'z := Q.Left;'#10'end.'#10);
  mReport := Search(RedWith('A.pas', 'R.Left'), 0);
  Assert.AreEqual(1, Integer(Length(mReport.Places)));
  Assert.AreEqual('A.pas', mReport.Places[0].FileName);
end;

/// <summary>AText in UTF-8 mit BOM.</summary>
function WithBom(const AText: string): TBytes;
begin
  Result := TBytes.Create($EF, $BB, $BF) + TEncoding.UTF8.GetBytes(AText);
end;

function TBreakingChangeRegressionTests.RedWithoutBom: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := TFile.ReadAllBytes(FGit.CopyName('A.pas'))[0] <> $EF;
    end;
end;

procedure TBreakingChangeRegressionTests.ChangedEncodingIsTheCause;
var
  mReport: TBreakingChangeReport;
  mText: string;
begin
  FGit.ChangeBytes('A.pas', WithBom(cOldUnit), TEncoding.UTF8.GetBytes(cNewUnit));
  mReport := Search(RedWithoutBom(), 0);
  mText := TBreakingChanges.Text(mReport).Replace(#13, '');
  Assert.AreEqual(3, mReport.Blocks, 'zwei Zeilen und das Format');
  Assert.AreEqual(1, Integer(Length(mReport.Places)));
  Assert.IsTrue(mReport.Places[0].Whole);
  Assert.Contains(mText, '  A.pas:1'#10'  ' + cFormatCause + 'UTF-8 mit BOM, LF → UTF-8 ohne BOM, LF');
  Assert.DoesNotContain(mText, cFormatHint);
  Assert.DoesNotContain(mText, ':= ');
  Assert.Contains(TBreakingChanges.Json(mReport), '"wholeFile":true,"formatChanged":true,"oldFormat":"UTF-8 mit BOM,');
end;

procedure TBreakingChangeRegressionTests.FormatAloneNamesBothFormats;
var
  mReport: TBreakingChangeReport;
begin
  FGit.ChangeBytes('A.pas', WithBom(cOldUnit), TEncoding.UTF8.GetBytes(cOldUnit));
  mReport := Search(RedWithoutBom(), 0);
  Assert.AreEqual(1, mReport.Blocks);
  Assert.Contains(TBreakingChanges.Text(mReport), cFormatCause + 'UTF-8 mit BOM, LF → UTF-8 ohne BOM, LF');
end;

procedure TBreakingChangeRegressionTests.LineAndFormatCauseTogether;
var
  mReport: TBreakingChangeReport;
begin
  FGit.ChangeBytes('A.pas', WithBom(cOldUnit), TEncoding.UTF8.GetBytes(cNewUnit));
  mReport := Search(
    function: Boolean
    begin
      Result := (TFile.ReadAllBytes(FGit.CopyName('A.pas'))[0] <> $EF) and FGit.Copied('A.pas').Contains('b := 20');
    end, 0);
  Assert.AreEqual(2, mReport.CauseBlocks, 'Zeile und Format');
  Assert.AreEqual(6, mReport.Places[0].Line);
  Assert.IsFalse(mReport.Places[0].FormatChanged);
  Assert.IsTrue(mReport.Places[1].FormatChanged);
end;

/// <summary>AText mit den Zeilenenden AName (LF oder CRLF) als Bytes.</summary>
function BytesWith(const AText, AName: string): TBytes;
begin
  if AName = 'CRLF' then
  begin
    Result := TEncoding.UTF8.GetBytes(AText.Replace(#10, #13#10));
  end
  else
  begin
    Result := TEncoding.UTF8.GetBytes(AText);
  end;
end;

procedure TBreakingChangeRegressionTests.ChangedLineBreaksAreTheCause;
var
  mReport: TBreakingChangeReport;
begin
  FGit.ChangeBytes('A.pas', BytesWith(cOldUnit, 'LF'), BytesWith(cNewUnit, 'CRLF'));
  mReport := Search(RedWith('A.pas', #13), 0);
  Assert.AreEqual(1, Integer(Length(mReport.Places)));
  Assert.Contains(TBreakingChanges.Text(mReport), cFormatCause + 'UTF-8 ohne BOM, LF → UTF-8 ohne BOM, CRLF');
end;

procedure TBreakingChangeRegressionTests.TextCauseLeavesFormatOut;
var
  mReport: TBreakingChangeReport;
begin
  FGit.ChangeBytes('A.pas', BytesWith(cOldUnit, 'LF'), BytesWith(cNewUnit, 'CRLF'));
  mReport := Search(RedWith('A.pas', 'b := 20'), 0);
  Assert.AreEqual(1, Integer(Length(mReport.Places)));
  Assert.AreEqual(6, mReport.Places[0].Line);
  Assert.IsFalse(mReport.Places[0].FormatChanged);
  Assert.DoesNotContain(TBreakingChanges.Text(mReport), cFormatHint);
end;

procedure TBreakingChangeRegressionTests.NeededEncodingIsOnlyMentioned;
var
  mReport: TBreakingChangeReport;
begin
  // Windows-1252 kennt kein Ω: Mit der alten Kodierung stünde dort ein Fragezeichen.
  FGit.ChangeBytes('A.pas', TEncoding.ASCII.GetBytes('unit A;'#10'// ') + TBytes.Create($E4) +
    TEncoding.ASCII.GetBytes(#10'x'#10'x'#10'end.'#10), TEncoding.UTF8.GetBytes('unit A;'#10'// ä'#10'x'#10'x'#10 +
    '// '#$03A9#10'end.'#10));
  mReport := Search(RedWith('A.pas', #$03A9), 0);
  Assert.AreEqual(1, mReport.Blocks);
  Assert.Contains(TBreakingChanges.Text(mReport), cFormatHint);
  Assert.Contains(TBreakingChanges.Json(mReport), '"formatChanged":true');
  Assert.DoesNotContain(TBreakingChanges.Json(mReport), '"oldFormat"');
end;

procedure TBreakingChangeRegressionTests.FirstUmlautIsNoFormatChange;
begin
  // Windows-1252: Das eine Byte über 127 macht die bisher reine ASCII-Datei zu ANSI.
  FGit.ChangeBytes('A.pas', TEncoding.ASCII.GetBytes('unit A;'#10'x'#10'end.'#10),
    TEncoding.ASCII.GetBytes('unit A;'#10'// ') + TBytes.Create($E4) + TEncoding.ASCII.GetBytes(#10'end.'#10));
  Assert.IsFalse(TBreakingChanges.Text(Search(
    function: Boolean
    begin
      Result := Length(TFile.ReadAllBytes(FGit.CopyName('A.pas'))) = 18;
    end, 0)).Contains(cFormatHint));
end;

procedure TBreakingChangeRegressionTests.UntrackedAgainCountsOnce;
var
  mReport: TBreakingChangeReport;
begin
  FGit.Change('A.pas', cOldUnit, cNewUnit);
  FGit.AddNew('A.pas', TEncoding.UTF8.GetBytes(cNewUnit));
  mReport := Search(RedWith('A.pas', 'b := 20'), 0);
  Assert.AreEqual(1, mReport.Files);
  Assert.AreEqual(2, mReport.Blocks);
  Assert.AreEqual(6, mReport.Places[0].Line);
end;

procedure TBreakingChangeRegressionTests.FoundMentionsOtherCauses;
var
  mReport: TBreakingChangeReport;
begin
  FGit.Change('A.pas', cOldUnit, cNewUnit);
  mReport := Search(RedWith('A.pas', '0;'), 0);
  Assert.AreEqual(1, Integer(Length(mReport.Places)), 'beide Blöcke machen den Test allein rot');
  Assert.Contains(TBreakingChanges.Text(mReport), cOtherCause);
  Assert.Contains(TBreakingChanges.Json(mReport), cOtherCause);
end;

procedure TBreakingChangeRegressionTests.ReusedResultsAreNoRuns;
var
  mReport: TBreakingChangeReport;
begin
  FGit.Change('A.pas', cOldUnit, cNewUnit);
  FGit.AddNew('Neu.pas', TEncoding.UTF8.GetBytes('unit Neu;'#10'end.'#10));
  FReachable := ['Neu.pas'];
  mReport := Search(RedWith('A.pas', 'b := 20'), 5);
  Assert.AreEqual<TBreakingChangeStatus>(TBreakingChangeStatus.RunLimit, mReport.Status);
  Assert.AreEqual(5, Integer(Length(mReport.Steps)));
  mReport := Search(RedWith('A.pas', 'b := 20'), 3);
  Assert.AreEqual<TBreakingChangeStatus>(TBreakingChangeStatus.RunLimit, mReport.Status);
  Assert.AreEqual(3, Integer(Length(mReport.Steps)), 'nach der ersten Suche ist kein Lauf mehr frei');
end;

procedure TBreakingChangeRegressionTests.LinkedFolderReachesPreselection;
var
  mHost: TBreakingChangeHost;
  mRequest: TBreakingChangeRequest;
  mGit: TGitCall;
begin
  FGit.Change('A.pas', cOldUnit, cNewUnit);
  mHost := Host(RedWith('A.pas', 'b := 20'));
  mGit := FGit.Git();
  mHost.Git := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      Result := (AArgs[0] = 'rev-parse') and (AArgs[1].StartsWith('--show'));
      if not Result then
      begin
        Exit(mGit(ARoot, AArgs).Ok(AOutput));
      end;
      AOutput := '/ziel'#10;
      if AArgs[1] = '--show-cdup' then
      begin
        AOutput := #10;
      end;
    end);
  mRequest := Default(TBreakingChangeRequest);
  mRequest.Folder := FGit.Repo;
  mRequest.Tests := ['A.B.C'];
  mRequest.DryRun := True;
  TBreakingChanges.Run(mRequest, mHost);
  Assert.AreEqual(FGit.Repo, FRoot);
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeRegressionTests);

end.
