unit Atlas.IDE.Build.ErrorInsight.Hosting.Service.Tests;

// Vergleich der Error Insight mit dem Compiler in der IDE (#567), ohne IDE: Nach einem Lauf ohne Fehler zählt das
// Statusfeld die unbestätigten Fehler, ein Lauf mit Fehlern oder eine nicht lesbare Error Insight lässt es
// verschwinden, die Einstellung schaltet den Vergleich ab, und mit dem Abmelden ist das Feld weg. Das einmalige Angebot
// (modaler Dialog) bleibt dem Handtest vorbehalten: Die Tests melden es als schon gemacht.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.ErrorInsight.Contract.Verdict;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasErrorInsightServiceTests = class
  private
    FEnabled: Boolean;
    FReadable: Boolean;
    FErrors: TArray<TAtlasInsightError>;
    FReadCalls: Integer;
    FReadProject: string;
    FStatusText: string;
    FStatusHint: string;
    function Insight(const AFileName: string; ALine: Integer): TAtlasInsightError;
    function Project: TAtlasCompileProject;
    procedure InstallServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SuccessfulRunCountsTheUnconfirmedErrors;
    [Test]
    procedure RunWithoutErrorsOfInsightShowsNothing;
    [Test]
    procedure FailedRunIsNotJudgedAndClearsTheField;
    [Test]
    procedure UnreadableInsightShowsNothing;
    [Test]
    procedure DisabledSettingSkipsTheCheck;
    [Test]
    procedure ChangedSettingRemovesTheField;
    [Test]
    procedure UninstallRemovesTheField;
    [Test]
    procedure RunsAfterUninstallAreIgnored;
  end;

implementation

uses
  Atlas.IDE.Build.ErrorInsight.Contract,
  Atlas.IDE.Build.ErrorInsight.Hosting.Service,
  Atlas.IDE.Build.ErrorInsight.Hosting.Texts;

{ TAtlasErrorInsightServiceTests }

procedure TAtlasErrorInsightServiceTests.Setup;
begin
  FEnabled := True;
  FReadable := True;
  FErrors := nil;
  FReadCalls := 0;
  FReadProject := '';
  FStatusText := '';
  FStatusHint := '';
  InstallServices;
end;

procedure TAtlasErrorInsightServiceTests.TearDown;
begin
  TAtlasIdeErrorInsight.Uninstall;
  FErrors := nil;
  FReadProject := '';
  FStatusText := '';
  FStatusHint := '';
end;

function TAtlasErrorInsightServiceTests.Insight(const AFileName: string; ALine: Integer): TAtlasInsightError;
begin
  Result := Default(TAtlasInsightError);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := 1;
  Result.Text := 'Undeklarierter Bezeichner';
end;

function TAtlasErrorInsightServiceTests.Project: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\App.dproj';
end;

procedure TAtlasErrorInsightServiceTests.InstallServices;
var
  mServices: TAtlasErrorInsightServices;
begin
  mServices := Default(TAtlasErrorInsightServices);
  mServices.Read :=
    function(const AProject: string; out AErrors: TArray<TAtlasInsightError>): Boolean
    begin
      Inc(FReadCalls);
      FReadProject := AProject;
      AErrors := FErrors;
      Result := FReadable;
    end;
  mServices.ShowStatus :=
    procedure(const AText, AHint: string)
    begin
      FStatusText := AText;
      FStatusHint := AHint;
    end;
  mServices.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  // Das Angebot gilt als gemacht: Der Dialog ist modal und gehört in den Handtest.
  mServices.Offered :=
    function: Boolean
    begin
      Result := True;
    end;
  TAtlasIdeErrorInsight.Install(mServices);
end;

procedure TAtlasErrorInsightServiceTests.SuccessfulRunCountsTheUnconfirmedErrors;
begin
  FErrors := [Insight('C:\P\A.pas', 12), Insight('C:\P\B.pas', 40)];
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreEqual('C:\P\App.dproj', FReadProject, 'gelesen wird für das gebaute Projekt');
  Assert.AreEqual(2, TAtlasIdeErrorInsight.UnconfirmedCount);
  Assert.AreEqual(TAtlasInsightStrings.Fmt(TAtlasInsightTextId.StatusText, [2]), FStatusText);
  Assert.AreEqual(TAtlasInsightStrings.Fmt(TAtlasInsightTextId.StatusHint, [2]), FStatusHint);
end;

procedure TAtlasErrorInsightServiceTests.RunWithoutErrorsOfInsightShowsNothing;
begin
  FErrors := nil;
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreEqual(1, FReadCalls);
  Assert.AreEqual(0, TAtlasIdeErrorInsight.UnconfirmedCount);
  Assert.AreEqual('', FStatusText);
end;

procedure TAtlasErrorInsightServiceTests.FailedRunIsNotJudgedAndClearsTheField;
begin
  FErrors := [Insight('C:\P\A.pas', 12)];
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreEqual(1, TAtlasIdeErrorInsight.UnconfirmedCount);
  TAtlasIdeErrorInsight.Evaluate(nil, Project, False);
  Assert.AreEqual(1, FReadCalls, 'ein fehlgeschlagener Lauf liest die Error Insight nicht');
  Assert.AreEqual(0, TAtlasIdeErrorInsight.UnconfirmedCount);
  Assert.AreEqual('', FStatusText);
end;

procedure TAtlasErrorInsightServiceTests.UnreadableInsightShowsNothing;
begin
  FErrors := [Insight('C:\P\A.pas', 12)];
  FReadable := False;
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreEqual(1, FReadCalls);
  Assert.AreEqual(0, TAtlasIdeErrorInsight.UnconfirmedCount);
  Assert.AreEqual('', FStatusText);
end;

procedure TAtlasErrorInsightServiceTests.DisabledSettingSkipsTheCheck;
begin
  FEnabled := False;
  FErrors := [Insight('C:\P\A.pas', 12)];
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreEqual(0, FReadCalls, 'ohne die Einstellung liest Atlas die Error Insight nicht');
  Assert.AreEqual(0, TAtlasIdeErrorInsight.UnconfirmedCount);
  Assert.AreEqual('', FStatusText);
end;

procedure TAtlasErrorInsightServiceTests.ChangedSettingRemovesTheField;
begin
  FErrors := [Insight('C:\P\A.pas', 12)];
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreNotEqual('', FStatusText);
  FEnabled := False;
  TAtlasIdeErrorInsight.SettingsChanged;
  Assert.AreEqual(0, TAtlasIdeErrorInsight.UnconfirmedCount);
  Assert.AreEqual('', FStatusText);
end;

procedure TAtlasErrorInsightServiceTests.UninstallRemovesTheField;
begin
  FErrors := [Insight('C:\P\A.pas', 12)];
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreNotEqual('', FStatusText);
  TAtlasIdeErrorInsight.Uninstall;
  Assert.AreEqual('', FStatusText, 'mit dem Abmelden ist das Feld weg');
  Assert.IsFalse(TAtlasIdeErrorInsight.Installed);
end;

procedure TAtlasErrorInsightServiceTests.RunsAfterUninstallAreIgnored;
begin
  TAtlasIdeErrorInsight.Uninstall;
  FErrors := [Insight('C:\P\A.pas', 12)];
  TAtlasIdeErrorInsight.Evaluate(nil, Project, True);
  Assert.AreEqual(0, FReadCalls, 'nach dem Abmelden erreicht nichts mehr das Modul');
  Assert.AreEqual('', FStatusText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasErrorInsightServiceTests);

end.
