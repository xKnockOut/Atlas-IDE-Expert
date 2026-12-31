unit Lsp.Internals.SbomComponents.Tests;

// Befehl atlas.server.sbomComponents (#3618, Lsp.Internals.SbomComponents): Die Komponenten für das Fenster „Atlas
// Components“
// mit Gruppe, fehlenden Angaben, Herkunft von Version und Lizenz, einbindenden Units und dem Stand der Map-Datei,
// dazu die Fehler ohne Projekt und wenn der Host scheitert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspSbomComponentsTests = class
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Die Antwort nennt Konfiguration, Plattform, Programm, Zahl der Units und die Map-Datei.</summary>
    [Test]
    procedure AnswersConfigPlatformAndMap;
    /// <summary>Jede Art von Komponente landet in ihrer Gruppe der Liste.</summary>
    [Test]
    procedure ComponentsKeepTheirGroups;
    /// <summary>Fehlende Version und Lizenz stehen unter missing, eine Lizenz nur mit Namen zählt als vorhanden.</summary>
    [Test]
    procedure MissingDetailsAreNamed;
    /// <summary>Woher Version und Lizenz kommen: Git-Tag, Commit, Lizenzdatei oder sbom.components.</summary>
    [Test]
    procedure SourcesOfVersionAndLicenseAreNamed;
    /// <summary>usedBy nennt das Programm und die Units des Projekts, die eine Unit der Komponente einbinden.</summary>
    [Test]
    procedure UsedByNamesProgramAndProjectUnits;
    /// <summary>Dateien (Laufzeitdateien) tragen Datei, Grund und Prüfsumme.</summary>
    [Test]
    procedure RuntimeFilesCarryFileReasonAndHash;
    /// <summary>Konfiguration und Plattform des Auftrags gehen an den Host; geschrieben wird nie.</summary>
    [Test]
    procedure RequestsNeverWrite;
    /// <summary>Ohne Projekt und wenn der Host scheitert, gibt es einen Fehler mit Grund.</summary>
    [Test]
    procedure RefusesMissingProjectAndHostFailure;
    /// <summary>Die Namen für Gruppe und Stand der Map-Datei sind für jeden Wert festgelegt.</summary>
    [Test]
    procedure NamesAreDefinedForEveryValue;
    /// <summary>Im Hintergrund (Zeitlimit der Anfrage, #3618): erst "pending", nach dem Lauf das Ergebnis einmal,
    /// danach wird neu gerechnet.</summary>
    [Test]
    procedure JobsAnswerPendingThenTheResultOnce;
    /// <summary>Scheitert der Lauf, kommt der Grund bei der nächsten Anfrage als Fehler.</summary>
    [Test]
    procedure JobsReportTheHostFailure;
    /// <summary>Ohne Projekt gleich ein Fehler, ohne Lauf.</summary>
    [Test]
    procedure JobsRefuseMissingProjectAtOnce;
    /// <summary>Ein Ergebnis, das älter als cFreshMs ist, kommt nicht mehr; es wird neu gerechnet.</summary>
    [Test]
    procedure JobsRecomputeStaleResults;
    /// <summary>atlas.server.sbom mit "background" läuft im Hintergrund, ohne sofort (Build-Pipeline).</summary>
    [Test]
    procedure SbomRunsInTheBackgroundOnlyWhenAsked;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Text.Json,
  Lsp.Contract.Sbom,
  Lsp.Internals.SbomComponents;

const
  cProject = 'C:\P\Kasse.dproj';
  cSpring = 'C:\Lib\Spring';
  cZeos = 'C:\Lib\Zeos';
  cProgram =
    'program Kasse;'#10 +
    'uses'#10 +
    '  Vcl.Forms,'#10 +
    '  MainForm in ''MainForm.pas'','#10 +
    '  Spring.Collections;'#10 +
    'begin'#10 +
    'end.'#10;
  cMainForm = 'unit MainForm; interface uses Spring.Collections, Zeos.Db; implementation end.';

var
  GRequest: TLspSbomRequest;
  /// <summary>Uhr der Hintergrundläufe in Millisekunden.</summary>
  GNow: UInt64;
  GHostError: string;

function Component(AKind: TSbomComponentKind; const ARef, AName, AVersion, ALicense: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := AKind;
  Result.Ref := ARef;
  Result.Name := AName;
  Result.Version := AVersion;
  Result.LicenseId := ALicense;
end;

function UnitOf(const AName: string; AOrigin: TSbomUnitOrigin; const AFile, ARoot: string): TSbomUnit;
begin
  Result := Default(TSbomUnit);
  Result.Name := AName;
  Result.Origin := AOrigin;
  Result.FileName := AFile;
  Result.Root := ARoot;
end;

function Reader(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, 'C:\P\Kasse.dpr') then
  begin
    AText := cProgram;
  end
  else if SameText(AFileName, 'C:\P\MainForm.pas') then
  begin
    AText := cMainForm;
  end
  else
  begin
    AText := '';
    Result := False;
  end;
end;

function Host(const ARequest: TLspSbomRequest; out AResult: TLspSbomResult; out AError: string): Boolean;
var
  mDocument: TSbomDocument;
  mVcl, mSpring, mZeos, mFile: TSbomComponent;
begin
  GRequest := ARequest;
  AError := GHostError;
  Result := GHostError = '';
  AResult := Default(TLspSbomResult);
  if not Result then
  begin
    Exit;
  end;
  mVcl := Component(TSbomComponentKind.Installation, 'install-vcl', 'Delphi VCL', '37.0', '');
  mVcl.LicenseName := 'Embarcadero EULA';
  mSpring := Component(TSbomComponentKind.Library_, 'lib-spring', 'Spring', '2.0.1', 'Apache-2.0');
  mSpring.Folder := cSpring;
  mSpring.UnitCount := 2;
  mSpring.Notes := ['version from git tag', 'license from LICENSE (text match)'];
  mZeos := Component(TSbomComponentKind.Library_, 'lib-zeos', 'ZeosLib', '', '');
  mZeos.Folder := cZeos;
  mZeos.Notes := ['version unknown', 'license unknown'];
  mFile := Component(TSbomComponentKind.RuntimeLibrary, 'dll-libeay32', 'libeay32.dll', '1.0.2.21', '');
  mFile.FileName := 'C:\P\Bin\libeay32.dll';
  mFile.Reason := 'loaded by Indy';
  mFile.Sha256 := 'abc123';
  mDocument := Default(TSbomDocument);
  mDocument.Root := Component(TSbomComponentKind.Application, 'root', 'Kasse', '1.0', '');
  mDocument.Config := ARequest.Config;
  mDocument.Platform := ARequest.Platform;
  mDocument.Components := [mVcl, mSpring, mZeos, mFile];
  mDocument.Units := [UnitOf('Spring.Collections', TSbomUnitOrigin.Library_, cSpring + '\Spring.Collections.pas',
    cSpring), UnitOf('Zeos.Db', TSbomUnitOrigin.Library_, cZeos + '\Zeos.Db.pas', cZeos),
    UnitOf('MainForm', TSbomUnitOrigin.Project, 'C:\P\MainForm.pas', '')];
  mDocument.MapState := TSbomMapState.Reconciled;
  mDocument.MapFile := 'C:\P\Bin\Kasse.map';
  mDocument.MapStamp := EncodeDate(2026, 12, 9) + EncodeTime(21, 40, 0, 0);
  AResult.Document := mDocument;
end;

function Run(const AProject, AConfig, APlatform: string): TJSONObject;
var
  mOptions: TJSONObject;
  mArguments: TJSONArray;
begin
  GHostError := '';
  mOptions := TJSONObject.Create;
  if AProject <> '' then
  begin
    mOptions.AddPair('project', AProject);
  end;
  mOptions.AddPair('config', AConfig);
  mOptions.AddPair('platform', APlatform);
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(mOptions);
    Result := TLspSbomComponents.Run(mArguments, Host, Reader);
  finally
    mArguments.Free;
  end;
end;

function NewJobs: TLspSbomJobs;
begin
  Result := TLspSbomJobs.Create(
    function: UInt64
    begin
      Result := GNow;
    end);
end;

function ArgumentsOf(const AProject: string): TJSONArray;
var
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
  if AProject <> '' then
  begin
    mOptions.AddPair('project', AProject);
  end;
  mOptions.AddPair('config', 'Debug');
  mOptions.AddPair('platform', 'Win32');
  Result := TJSONArray.Create;
  Result.AddElement(mOptions);
end;

/// <summary>Anfrage an AJobs; Fehlermeldung in AError ('' ohne), sonst die Antwort.</summary>
function Ask(AJobs: TLspSbomJobs; const AProject: string; out AError: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  Result := nil;
  AError := '';
  mArguments := ArgumentsOf(AProject);
  try
    try
      Result := AJobs.Components(mArguments, Host, Reader);
    except
      on E: EJsonRpcError do
      begin
        AError := E.Message;
      end;
    end;
  finally
    mArguments.Free;
  end;
end;

function ItemNamed(const AAnswer: TJSONObject; const AName: string): TJSONObject;
var
  mItem: TJSONObject;
begin
  for mItem in TJsonRead.Objects(AAnswer, 'components') do
  begin
    if TJsonRead.Text(mItem, 'name') = AName then
    begin
      Exit(mItem);
    end;
  end;
  Result := nil;
end;

function Joined(const AItem: TJSONObject; const AName: string): string;
begin
  Result := string.Join(',', TJsonRead.Strings(AItem, AName));
end;

{ TLspSbomComponentsTests }

procedure TLspSbomComponentsTests.TearDown;
begin
  GRequest := Default(TLspSbomRequest);
  GHostError := '';
  GNow := 0;
end;

procedure TLspSbomComponentsTests.AnswersConfigPlatformAndMap;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cProject, 'Release', 'Win64');
  try
    Assert.AreEqual('Release', TJsonRead.Text(mAnswer, 'config'));
    Assert.AreEqual('Win64', TJsonRead.Text(mAnswer, 'platform'));
    Assert.AreEqual('Kasse', TJsonRead.Text(mAnswer, 'root'));
    Assert.AreEqual(3, TJsonRead.Int(mAnswer, 'units'));
    Assert.AreEqual('reconciled', TJsonRead.Text(mAnswer, 'mapState'));
    Assert.AreEqual('C:\P\Bin\Kasse.map', TJsonRead.Text(mAnswer, 'mapFile'));
    Assert.AreEqual('2026-12-09T21:40:00.000Z', TJsonRead.Text(mAnswer, 'mapStamp'));
    Assert.AreEqual(4, Integer(Length(TJsonRead.Objects(mAnswer, 'components'))));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomComponentsTests.ComponentsKeepTheirGroups;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cProject, 'Release', 'Win32');
  try
    Assert.AreEqual('installation', TJsonRead.Text(ItemNamed(mAnswer, 'Delphi VCL'), 'origin'));
    Assert.AreEqual('library', TJsonRead.Text(ItemNamed(mAnswer, 'Spring'), 'origin'));
    Assert.AreEqual('runtimeFile', TJsonRead.Text(ItemNamed(mAnswer, 'libeay32.dll'), 'origin'));
    Assert.AreEqual('lib-spring', TJsonRead.Text(ItemNamed(mAnswer, 'Spring'), 'id'));
    Assert.AreEqual(cSpring, TJsonRead.Text(ItemNamed(mAnswer, 'Spring'), 'folder'));
    Assert.AreEqual(2, TJsonRead.Int(ItemNamed(mAnswer, 'Spring'), 'units'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomComponentsTests.MissingDetailsAreNamed;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cProject, 'Release', 'Win32');
  try
    Assert.AreEqual('', Joined(ItemNamed(mAnswer, 'Spring'), 'missing'));
    Assert.AreEqual('version,license', Joined(ItemNamed(mAnswer, 'ZeosLib'), 'missing'));
    Assert.AreEqual('license', Joined(ItemNamed(mAnswer, 'libeay32.dll'), 'missing'));
    Assert.AreEqual('', Joined(ItemNamed(mAnswer, 'Delphi VCL'), 'missing'), 'Lizenz nur als Name zählt');
    Assert.AreEqual('Embarcadero EULA', TJsonRead.Text(ItemNamed(mAnswer, 'Delphi VCL'), 'license'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomComponentsTests.SourcesOfVersionAndLicenseAreNamed;
var
  mSpring, mComponent: TSbomComponent;
begin
  mSpring := Component(TSbomComponentKind.Library_, 'x', 'Spring', '2.0.1', 'Apache-2.0');
  mSpring.Notes := ['version from git tag', 'license from LICENSE (text match)'];
  Assert.AreEqual('gitTag', TLspSbomComponents.VersionSource(mSpring));
  Assert.AreEqual('LICENSE', TLspSbomComponents.LicenseSource(mSpring));
  mComponent := Component(TSbomComponentKind.Library_, 'x', 'A', '9f3c2d1', 'MIT');
  mComponent.Notes := ['version from git commit', 'details from sbom.components'];
  Assert.AreEqual('gitCommit', TLspSbomComponents.VersionSource(mComponent), 'Commit');
  Assert.AreEqual('settings', TLspSbomComponents.LicenseSource(mComponent), 'ohne Lizenzdatei aus den Einstellungen');
  mComponent.Notes := ['details from sbom.components'];
  Assert.AreEqual('settings', TLspSbomComponents.VersionSource(mComponent), 'Einstellungen vor Git');
  mComponent := Component(TSbomComponentKind.Library_, 'x', 'B', '', '');
  mComponent.Notes := ['version unknown', 'license unknown'];
  Assert.AreEqual('', TLspSbomComponents.VersionSource(mComponent), 'ohne Version keine Quelle');
  Assert.AreEqual('', TLspSbomComponents.LicenseSource(mComponent), 'ohne Lizenz keine Quelle');
end;

procedure TLspSbomComponentsTests.UsedByNamesProgramAndProjectUnits;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cProject, 'Release', 'Win32');
  try
    Assert.AreEqual('Kasse,MainForm', Joined(ItemNamed(mAnswer, 'Spring'), 'usedBy'));
    Assert.AreEqual('MainForm', Joined(ItemNamed(mAnswer, 'ZeosLib'), 'usedBy'));
    Assert.AreEqual('', Joined(ItemNamed(mAnswer, 'libeay32.dll'), 'usedBy'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomComponentsTests.RuntimeFilesCarryFileReasonAndHash;
var
  mAnswer: TJSONObject;
  mItem: TJSONObject;
begin
  mAnswer := Run(cProject, 'Release', 'Win32');
  try
    mItem := ItemNamed(mAnswer, 'libeay32.dll');
    Assert.AreEqual('C:\P\Bin\libeay32.dll', TJsonRead.Text(mItem, 'file'));
    Assert.AreEqual('loaded by Indy', TJsonRead.Text(mItem, 'reason'));
    Assert.AreEqual('abc123', TJsonRead.Text(mItem, 'sha256'));
    Assert.AreEqual('1.0.2.21', TJsonRead.Text(mItem, 'version'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomComponentsTests.RequestsNeverWrite;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cProject, 'Debug', 'Win64');
  try
    Assert.AreEqual(cProject, GRequest.Project);
    Assert.AreEqual('Debug', GRequest.Config);
    Assert.AreEqual('Win64', GRequest.Platform);
    Assert.IsFalse(GRequest.Write, 'das Fenster schreibt keine Datei');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomComponentsTests.RefusesMissingProjectAndHostFailure;
var
  mMessage: string;
  mArguments: TJSONArray;
begin
  mMessage := '';
  try
    Run('', 'Release', 'Win32').Free;
  except
    on E: EJsonRpcError do
    begin
      mMessage := E.Message;
    end;
  end;
  Assert.AreNotEqual('', mMessage, 'ohne Projekt ein Fehler');
  mMessage := '';
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.Create.AddPair('project', cProject));
    GHostError := 'Das Projekt ist nicht geladen.';
    try
      TLspSbomComponents.Run(mArguments, Host, Reader).Free;
    except
      on E: EJsonRpcError do
      begin
        mMessage := E.Message;
      end;
    end;
  finally
    mArguments.Free;
    GHostError := '';
  end;
  Assert.AreEqual('Das Projekt ist nicht geladen.', mMessage);
end;

procedure TLspSbomComponentsTests.NamesAreDefinedForEveryValue;
var
  mKind: Integer;
  mState: Integer;
  mSeen: string;
begin
  mSeen := '';
  for mKind := Ord(Low(TSbomComponentKind)) to Ord(High(TSbomComponentKind)) do
  begin
    if TSbomComponentKind(mKind) in [TSbomComponentKind.Application, TSbomComponentKind.Package] then
    begin
      Assert.AreEqual('', TLspSbomComponents.OriginName(TSbomComponentKind(mKind)), 'das Projekt selbst hat keine Gruppe');
    end
    else
    begin
      Assert.AreNotEqual('', TLspSbomComponents.OriginName(TSbomComponentKind(mKind)),
        'Gruppe für Art ' + IntToStr(mKind));
    end;
  end;
  for mState := Ord(Low(TSbomMapState)) to Ord(High(TSbomMapState)) do
  begin
    Assert.AreEqual(0, Pos('|' + TLspSbomComponents.MapStateName(TSbomMapState(mState)) + '|', mSeen),
      'verschiedene Namen');
    mSeen := mSeen + '|' + TLspSbomComponents.MapStateName(TSbomMapState(mState)) + '|';
  end;
end;

procedure TLspSbomComponentsTests.JobsAnswerPendingThenTheResultOnce;
var
  mJobs: TLspSbomJobs;
  mAnswer: TJSONObject;
  mError: string;
begin
  mJobs := NewJobs;
  try
    mAnswer := Ask(mJobs, cProject, mError);
    try
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'pending'), 'erst im Hintergrund');
      Assert.AreEqual(cProject, TJsonRead.Text(mAnswer, 'project'));
    finally
      mAnswer.Free;
    end;
    mJobs.WaitIdle;
    mAnswer := Ask(mJobs, cProject, mError);
    try
      Assert.IsFalse(TJsonRead.Flag(mAnswer, 'pending'), 'Ergebnis da');
      Assert.AreEqual(4, Integer(Length(TJsonRead.Objects(mAnswer, 'components'))));
      Assert.AreEqual('Debug', GRequest.Config);
    finally
      mAnswer.Free;
    end;
    mAnswer := Ask(mJobs, cProject, mError);
    try
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'pending'), 'das Ergebnis gilt nur einmal');
    finally
      mAnswer.Free;
    end;
    mJobs.WaitIdle;
    Assert.AreEqual(2, mJobs.Jobs);
  finally
    mJobs.Free;
  end;
end;

procedure TLspSbomComponentsTests.JobsReportTheHostFailure;
var
  mJobs: TLspSbomJobs;
  mAnswer: TJSONObject;
  mError: string;
begin
  GHostError := 'Das Projekt ist nicht geladen.';
  mJobs := NewJobs;
  try
    Ask(mJobs, cProject, mError).Free;
    mJobs.WaitIdle;
    mAnswer := Ask(mJobs, cProject, mError);
    Assert.IsNull(mAnswer);
    Assert.AreEqual('Das Projekt ist nicht geladen.', mError);
  finally
    mJobs.Free;
  end;
end;

procedure TLspSbomComponentsTests.JobsRefuseMissingProjectAtOnce;
var
  mJobs: TLspSbomJobs;
  mAnswer: TJSONObject;
  mError: string;
begin
  mJobs := NewJobs;
  try
    mAnswer := Ask(mJobs, '', mError);
    Assert.IsNull(mAnswer);
    Assert.AreNotEqual('', mError);
    Assert.AreEqual(0, mJobs.Jobs);
  finally
    mJobs.Free;
  end;
end;

procedure TLspSbomComponentsTests.JobsRecomputeStaleResults;
var
  mJobs: TLspSbomJobs;
  mAnswer: TJSONObject;
  mError: string;
begin
  GNow := 1000;
  mJobs := NewJobs;
  try
    Ask(mJobs, cProject, mError).Free;
    mJobs.WaitIdle;
    GNow := 1000 + TLspSbomJobs.cFreshMs + 1;
    mAnswer := Ask(mJobs, cProject, mError);
    try
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'pending'), 'zu alt');
    finally
      mAnswer.Free;
    end;
    mJobs.WaitIdle;
    Assert.AreEqual(2, mJobs.Jobs, 'neu gerechnet');
    mAnswer := Ask(mJobs, cProject, mError);
    try
      Assert.IsFalse(TJsonRead.Flag(mAnswer, 'pending'), 'frisch');
    finally
      mAnswer.Free;
    end;
  finally
    mJobs.Free;
  end;
end;

/// <summary>Anfrage atlas.server.sbom an AJobs.</summary>
function AskSbom(AJobs: TLspSbomJobs; ABackground: Boolean): TJSONObject;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
  mOptions.AddPair('project', cProject);
  mOptions.AddPair('background', TJSONBool.Create(ABackground));
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(mOptions);
    Result := AJobs.Sbom(mArguments, Host, Reader);
  finally
    mArguments.Free;
  end;
end;

procedure TLspSbomComponentsTests.SbomRunsInTheBackgroundOnlyWhenAsked;
var
  mJobs: TLspSbomJobs;
  mAnswer: TJSONObject;
begin
  mJobs := NewJobs;
  try
    mAnswer := AskSbom(mJobs, False);
    try
      Assert.AreEqual(4, TJsonRead.Int(mAnswer, 'components'), 'ohne Hintergrund sofort');
      Assert.AreEqual(0, mJobs.Jobs);
    finally
      mAnswer.Free;
    end;
    mAnswer := AskSbom(mJobs, True);
    try
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'pending'));
    finally
      mAnswer.Free;
    end;
    mJobs.WaitIdle;
    mAnswer := AskSbom(mJobs, True);
    try
      Assert.IsFalse(TJsonRead.Flag(mAnswer, 'pending'));
      Assert.AreEqual(4, TJsonRead.Int(mAnswer, 'components'));
    finally
      mAnswer.Free;
    end;
  finally
    mJobs.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspSbomComponentsTests);

end.
