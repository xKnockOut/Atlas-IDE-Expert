unit Lsp.Adapters.CoChange.Tests;

// Tests des Befehls atlas.server.coChange (#3921): Projektdatei an den Dienst der Komposition, Befunde je Datei als
// Diagnosen des Protokolls, Grund ohne Arbeitskopie und Fehler ohne Projektangabe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspCoChangeTests = class
  private
    FAsked: string;
    /// <summary>Antwort auf AArguments als JSON-Text; der Dienst meldet einen Befund an README.md, mit AError
    /// stattdessen diesen Grund.</summary>
    function Run(const AArguments, AError: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Datei und Diagnose mit Regel, Schweregrad und Text.</summary>
    [Test]
    procedure AnswersFindingsPerFile;
    /// <summary>Ohne Arbeitskopie: leere Liste und der Grund.</summary>
    [Test]
    procedure ReasonInsteadOfFindings;
    /// <summary>Ungespeicherte Dateien ("unsaved", #4320) gehen an den Dienst; ohne das Feld (älteres Plugin) keine.
    /// </summary>
    [Test]
    procedure UnsavedFilesReachTheService;
    /// <summary>Ob das Projekt Regeln hat, steht in der Antwort (#4320).</summary>
    [Test]
    procedure AnswerSaysWhetherRulesExist;
    /// <summary>Ohne Projektdatei fragt der Befehl nichts.</summary>
    [Test]
    procedure MissingProjectIsAnError;
    /// <summary>Ohne Dienst (kein Arbeitsbereich) gibt es keine Befunde.</summary>
    [Test]
    procedure WithoutServiceNothingIsFound;
    /// <summary>Scheitert der Dienst mit einer Ausnahme, geht sie an den Aufrufer; die angefangene Antwort bleibt
    /// nicht liegen (Leckmonitor).</summary>
    [Test]
    procedure FailingServiceRaisesWithoutLeak;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Lsp.Adapters.CoChange,
  Atlas.Common.Severity.Contract;

/// <summary>Ein fehlender Partner an README.md, Schweregrad Fehler.</summary>
function ReadmeFinding: TArray<TCheckedFile>;
var
  mFile: TCheckedFile;
  mFinding: TRuleFinding;
begin
  mFinding := Default(TRuleFinding);
  mFinding.RuleId := 'co-change-missing';
  mFinding.Severity := TRuleSeverity.Error;
  mFinding.Message := 'README_DE.md fehlt';
  mFile := Default(TCheckedFile);
  mFile.Path := 'README.md';
  mFile.FullPath := 'C:\P\README.md';
  mFile.Findings := TArray<TRuleFinding>.Create(mFinding);
  Result := TArray<TCheckedFile>.Create(mFile);
end;

/// <summary>Führt ACommand mit den JSON-Argumenten AArguments aus; Antwort als JSON-Text.</summary>
function Execute(ACommand: TLspCoChange; const AArguments: string): string;
var
  mArguments: TJSONArray;
  mResult: TJSONValue;
begin
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    mResult := ACommand.Execute(mArguments);
  finally
    mArguments.Free;
  end;
  try
    Result := mResult.ToJSON([]);
  finally
    mResult.Free;
  end;
end;

procedure TLspCoChangeTests.Setup;
begin
  FAsked := '';
end;

procedure TLspCoChangeTests.TearDown;
begin
  FAsked := '';
end;

function TLspCoChangeTests.Run(const AArguments, AError: string): string;
var
  mCommand: TLspCoChange;
begin
  mCommand := TLspCoChange.Create(
    function(const AProjectFile: string; const AUnsaved: TArray<string>): TLspCoChangeAnswer
    begin
      FAsked := FAsked + AProjectFile + ';' + string.Join('|', AUnsaved);
      Result := Default(TLspCoChangeAnswer);
      Result.HasRules := True;
      Result.Reason := AError;
      if AError = '' then
      begin
        Result.Files := ReadmeFinding;
      end;
    end);
  try
    Result := Execute(mCommand, AArguments);
  finally
    mCommand.Free;
  end;
end;

procedure TLspCoChangeTests.AnswersFindingsPerFile;
var
  mAnswer: string;
begin
  mAnswer := Run('[{"project":"C:\\P\\Kasse.dproj"}]', '');
  Assert.AreEqual('C:\P\Kasse.dproj;', FAsked);
  Assert.Contains(mAnswer, '"file":"C:\\P\\README.md"');
  Assert.Contains(mAnswer, '"diagnostics":[{');
  Assert.Contains(mAnswer, '"code":"co-change-missing"');
  Assert.Contains(mAnswer, '"severity":1');
  Assert.Contains(mAnswer, '"message":"README_DE.md fehlt"');
  Assert.DoesNotContain(mAnswer, '"note"');
end;

procedure TLspCoChangeTests.ReasonInsteadOfFindings;
begin
  Assert.AreEqual('{"files":[],"rules":true,"note":"keine Arbeitskopie"}',
    Run('[{"project":"C:\\P\\Kasse.dproj"}]', 'keine Arbeitskopie'));
end;

procedure TLspCoChangeTests.UnsavedFilesReachTheService;
begin
  Run('[{"project":"K.dproj","unsaved":["C:\\P\\A.pas","C:\\P\\B.md"]}]', '');
  Assert.AreEqual('K.dproj;C:\P\A.pas|C:\P\B.md', FAsked);
end;

procedure TLspCoChangeTests.AnswerSaysWhetherRulesExist;
var
  mCommand: TLspCoChange;
begin
  Assert.Contains(Run('[{"project":"K.dproj"}]', ''), '"rules":true');
  mCommand := TLspCoChange.Create(
    function(const AProjectFile: string; const AUnsaved: TArray<string>): TLspCoChangeAnswer
    begin
      Result := Default(TLspCoChangeAnswer);
    end);
  try
    Assert.AreEqual('{"files":[]}', Execute(mCommand, '[{"project":"K.dproj"}]'), 'ohne Regeln');
  finally
    mCommand.Free;
  end;
end;

procedure TLspCoChangeTests.MissingProjectIsAnError;
begin
  Assert.Contains(Run('[]', ''), '"error"');
  Assert.Contains(Run('[{}]', ''), '"error"');
  Assert.AreEqual('', FAsked);
end;

procedure TLspCoChangeTests.WithoutServiceNothingIsFound;
var
  mCommand: TLspCoChange;
begin
  mCommand := TLspCoChange.Create(nil);
  try
    Assert.AreEqual('{"files":[]}', Execute(mCommand, '[{"project":"C:\\P\\Kasse.dproj"}]'));
  finally
    mCommand.Free;
  end;
end;

procedure TLspCoChangeTests.FailingServiceRaisesWithoutLeak;
var
  mCommand: TLspCoChange;
begin
  mCommand := TLspCoChange.Create(
    function(const AProjectFile: string; const AUnsaved: TArray<string>): TLspCoChangeAnswer
    begin
      raise EInvalidOpException.Create('Dienst kaputt');
    end);
  try
    Assert.WillRaise(
      procedure
      begin
        Execute(mCommand, '[{"project":"C:\\P\\Kasse.dproj"}]');
      end, EInvalidOpException);
  finally
    mCommand.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCoChangeTests);

end.
