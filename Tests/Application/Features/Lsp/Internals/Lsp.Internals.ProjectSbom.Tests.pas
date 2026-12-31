unit Lsp.Internals.ProjectSbom.Tests;

// Befehl atlas.server.sbom (#3617, Lsp.Internals.ProjectSbom): Antwort mit Format, Zahl der Komponenten, Datei und
// Befunden,
// Weitergabe von Konfiguration, Plattform und Schreiben an den Host, Fundstelle im uses des Programms und die Fehler
// ohne Projekt, bei unbekanntem Format und wenn der Host scheitert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspProjectSbomTests = class
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Die Antwort nennt Format, Zahl der Komponenten, Zieldatei, Schreibstand und die Befunde.</summary>
    [Test]
    procedure AnswersFormatCountFileAndProblems;
    /// <summary>Konfiguration, Plattform, Format und Schreiben kommen beim Host an; eine URI wird zum Pfad.</summary>
    [Test]
    procedure PassesTheRequestToTheHost;
    /// <summary>Ein Befund nennt die Zeile des ersten uses-Eintrags im Programm, der eine Unit der Bibliothek nennt.
    /// </summary>
    [Test]
    procedure ProblemNamesTheUsesLineOfTheProgram;
    /// <summary>Kommt die Bibliothek nicht direkt im Programm vor, bleiben Datei und Zeile leer.</summary>
    [Test]
    procedure IndirectLibraryHasNoLocation;
    /// <summary>Ein Befund an einer Laufzeitdatei (#3616) steht am uses-Eintrag der Unit, die sie lädt, und trägt die
    /// ganze Meldung.</summary>
    [Test]
    procedure RuntimeLibraryNamesTheLoadingUnit;
    /// <summary>Ohne .dpr gilt die .dpk neben der Projektdatei.</summary>
    [Test]
    procedure PackageSourceIsTheFallback;
    /// <summary>Zeilenkommentare zählen nicht, ganze Namen zählen, nach dem ersten begin ist Schluss.</summary>
    [Test]
    procedure UsesLineMatchesWholeNamesInTheUsesPartOnly;
    /// <summary>Jede Art hat eine eigene Kennung.</summary>
    [Test]
    procedure KindNamesAreDistinct;
    [Test]
    procedure NoProjectIsInvalidParams;
    [Test]
    procedure UnknownFormatIsInvalidParams;
    /// <summary>Scheitert der Host, geht sein Grund an den Aufrufer.</summary>
    [Test]
    procedure HostFailureIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Text.Json,
  Lsp.Contract.Sbom,
  Lsp.Internals.ProjectSbom;

const
  cProject = 'C:\P\Kasse.dproj';
  cLibrary = 'C:\Lib\Zeos';
  cProgram =
    'program Kasse;'#10 +
    'uses'#10 +
    '  Vcl.Forms,'#10 +
    '  // Zeos.Db kommt später'#10 +
    '  MainForm in ''MainForm.pas'','#10 +
    '  Zeos.Db,'#10 +
    '  Spring.Collections;'#10 +
    'begin'#10 +
    '  Zeos.Db.Run;'#10 +
    'end.'#10;

var
  GRequest: TLspSbomRequest;
  GHostError: string;
  GProgramFile: string;
  GProblemFolder: string;
  /// <summary>Unit, die die Laufzeitdatei des Befunds lädt; '' = Befund an der Bibliothek.</summary>
  GLoadedBy: string;

function Reader(const AFileName: string; out AText: string): Boolean;
begin
  Result := SameText(AFileName, GProgramFile);
  if Result then
  begin
    AText := cProgram;
  end
  else
  begin
    AText := '';
  end;
end;

function Host(const ARequest: TLspSbomRequest; out AResult: TLspSbomResult; out AError: string): Boolean;
var
  mUnit: TSbomUnit;
  mProblem: TSbomProblem;
begin
  GRequest := ARequest;
  AError := GHostError;
  Result := GHostError = '';
  AResult := Default(TLspSbomResult);
  if not Result then
  begin
    Exit;
  end;
  AResult.Document.Components := [Default(TSbomComponent), Default(TSbomComponent)];
  mUnit := Default(TSbomUnit);
  mUnit.Name := 'Zeos.Db';
  mUnit.Origin := TSbomUnitOrigin.Library_;
  mUnit.Root := cLibrary;
  AResult.Document.Units := [mUnit];
  AResult.FileName := 'C:\P\Bin\Kasse.cdx.json';
  AResult.Written := ARequest.Write;
  mProblem := Default(TSbomProblem);
  mProblem.Kind := TSbomProblemKind.LicenseDenied;
  mProblem.Component := 'ZeosLib';
  mProblem.Folder := GProblemFolder;
  mProblem.License := 'GPL-3.0-only';
  mProblem.LicenseId := 'GPL-3.0-only';
  mProblem.Pattern := 'GPL-*';
  if GLoadedBy <> '' then
  begin
    mProblem := Default(TSbomProblem);
    mProblem.Kind := TSbomProblemKind.Vulnerability;
    mProblem.Component := 'libeay32.dll';
    mProblem.LoadedBy := GLoadedBy;
    mProblem.Detail := 'libeay32.dll: CVE-2023-0286';
  end;
  AResult.Problems := [mProblem];
end;

function Arguments(const AProject, AConfig, APlatform, AFormat: string; AWrite: Boolean): TJSONArray;
var
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
  if AProject <> '' then
  begin
    mOptions.AddPair('project', AProject);
  end;
  mOptions.AddPair('config', AConfig);
  mOptions.AddPair('platform', APlatform);
  if AFormat <> '' then
  begin
    mOptions.AddPair('format', AFormat);
  end;
  mOptions.AddPair('write', TJSONBool.Create(AWrite));
  Result := TJSONArray.Create;
  Result.AddElement(mOptions);
end;

function Run(const AProject, AConfig, APlatform, AFormat: string; AWrite: Boolean): TJSONObject;
var
  mArguments: TJSONArray;
begin
  GProgramFile := 'C:\P\Kasse.dpr';
  GProblemFolder := cLibrary;
  GHostError := '';
  mArguments := Arguments(AProject, AConfig, APlatform, AFormat, AWrite);
  try
    Result := TLspProjectSbom.Run(mArguments, Host, Reader);
  finally
    mArguments.Free;
  end;
end;

function ProblemAt(const AAnswer: TJSONObject; AIndex: Integer): TJSONObject;
begin
  Result := TJsonRead.Items(AAnswer, 'problems').Items[AIndex] as TJSONObject;
end;

{ TLspProjectSbomTests }

procedure TLspProjectSbomTests.TearDown;
begin
  GRequest := Default(TLspSbomRequest);
  GHostError := '';
  GProgramFile := '';
  GProblemFolder := '';
  GLoadedBy := '';
end;

procedure TLspProjectSbomTests.AnswersFormatCountFileAndProblems;
var
  mAnswer, mProblem: TJSONObject;
begin
  mAnswer := Run(cProject, 'Release', 'Win32', 'cyclonedx', False);
  try
    Assert.AreEqual('CycloneDX 1.6', TJsonRead.Text(mAnswer, 'format'));
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'components'));
    Assert.AreEqual('C:\P\Bin\Kasse.cdx.json', TJsonRead.Text(mAnswer, 'file'));
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'written'));
    Assert.IsTrue(GRequest.CheckVulnerabilities, 'vor dem Build mit Abgleich');
    Assert.AreEqual(1, TJsonRead.Items(mAnswer, 'problems').Count);
    mProblem := ProblemAt(mAnswer, 0);
    Assert.AreEqual('licenseDenied', TJsonRead.Text(mProblem, 'kind'));
    Assert.AreEqual('ZeosLib', TJsonRead.Text(mProblem, 'component'));
    Assert.AreEqual('GPL-3.0-only', TJsonRead.Text(mProblem, 'license'));
    Assert.AreEqual('GPL-3.0-only', TJsonRead.Text(mProblem, 'licenseId'));
    Assert.AreEqual('GPL-*', TJsonRead.Text(mProblem, 'pattern'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectSbomTests.PassesTheRequestToTheHost;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run('file:///C:/P/Kasse.dproj', 'Ship', 'Win64', 'spdx', True);
  try
    Assert.IsTrue(GRequest.Project.EndsWith('Kasse.dproj'), GRequest.Project);
    Assert.IsFalse(GRequest.Project.StartsWith('file:'), 'die URI wird zum Pfad');
    Assert.AreEqual('Ship', GRequest.Config);
    Assert.AreEqual('Win64', GRequest.Platform);
    Assert.AreEqual(Ord(TSbomFormat.Spdx), Ord(GRequest.Format));
    Assert.IsTrue(GRequest.Write);
    Assert.IsFalse(GRequest.CheckVulnerabilities, 'beim Schreiben fragt niemand nach Schwachstellen');
    Assert.AreEqual('SPDX 3.0.1', TJsonRead.Text(mAnswer, 'format'));
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'written'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectSbomTests.ProblemNamesTheUsesLineOfTheProgram;
var
  mAnswer, mProblem: TJSONObject;
begin
  mAnswer := Run(cProject, '', '', '', False);
  try
    mProblem := ProblemAt(mAnswer, 0);
    Assert.AreEqual('C:\P\Kasse.dpr', TJsonRead.Text(mProblem, 'file'));
    Assert.AreEqual(6, TJsonRead.Int(mProblem, 'line'), 'Zeos.Db steht in Zeile 6');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectSbomTests.IndirectLibraryHasNoLocation;
var
  mArguments: TJSONArray;
  mAnswer, mProblem: TJSONObject;
begin
  GProgramFile := 'C:\P\Kasse.dpr';
  GHostError := '';
  GProblemFolder := 'C:\Lib\Andere';
  mArguments := Arguments(cProject, '', '', '', False);
  try
    mAnswer := TLspProjectSbom.Run(mArguments, Host, Reader);
  finally
    mArguments.Free;
  end;
  try
    mProblem := ProblemAt(mAnswer, 0);
    Assert.AreEqual('', TJsonRead.Text(mProblem, 'file'));
    Assert.AreEqual(0, TJsonRead.Int(mProblem, 'line'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectSbomTests.RuntimeLibraryNamesTheLoadingUnit;
var
  mAnswer, mProblem: TJSONObject;
begin
  GLoadedBy := 'spring.collections';
  mAnswer := Run('C:\P\Kasse.dproj', 'Release', 'Win32', '', False);
  try
    mProblem := ProblemAt(mAnswer, 0);
    Assert.AreEqual('vulnerability', TJsonRead.Text(mProblem, 'kind'));
    Assert.AreEqual('libeay32.dll', TJsonRead.Text(mProblem, 'component'));
    Assert.AreEqual('libeay32.dll: CVE-2023-0286', TJsonRead.Text(mProblem, 'detail'));
    Assert.AreEqual(7, TJsonRead.Int(mProblem, 'line'), 'Spring.Collections steht in Zeile 7');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectSbomTests.PackageSourceIsTheFallback;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  GProgramFile := 'C:\P\Kasse.dpk';
  GHostError := '';
  GProblemFolder := cLibrary;
  mArguments := Arguments(cProject, '', '', '', False);
  try
    mAnswer := TLspProjectSbom.Run(mArguments, Host, Reader);
  finally
    mArguments.Free;
  end;
  try
    Assert.AreEqual('C:\P\Kasse.dpk', TJsonRead.Text(ProblemAt(mAnswer, 0), 'file'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectSbomTests.UsesLineMatchesWholeNamesInTheUsesPartOnly;
begin
  Assert.AreEqual(3, TLspProjectSbom.UsesLine(cProgram, ['vcl.forms']), 'Groß-/Kleinschreibung egal');
  Assert.AreEqual(0, TLspProjectSbom.UsesLine(cProgram, ['Spring']), 'nur ganze Namen');
  Assert.AreEqual(7, TLspProjectSbom.UsesLine(cProgram, ['Spring.Collections']));
  Assert.AreEqual(6, TLspProjectSbom.UsesLine(cProgram, ['Nichts.Da', 'Zeos.Db']), 'der erste Treffer zählt');
  Assert.AreEqual(0, TLspProjectSbom.UsesLine(cProgram, nil));
  Assert.AreEqual(0, TLspProjectSbom.UsesLine('program P;'#10'begin'#10'  Zeos.Db.Run;'#10'end.', ['Zeos.Db']),
    'nach begin ist Schluss');
end;

procedure TLspProjectSbomTests.KindNamesAreDistinct;
var
  mKind: TSbomProblemKind;
  mNames: TArray<string>;
  mIndex, mOther: Integer;
begin
  mNames := nil;
  for mKind := Low(TSbomProblemKind) to High(TSbomProblemKind) do
  begin
    mNames := mNames + [TLspProjectSbom.KindName(mKind)];
  end;
  for mIndex := 0 to High(mNames) do
  begin
    for mOther := mIndex + 1 to High(mNames) do
    begin
      Assert.AreNotEqual(mNames[mIndex], mNames[mOther]);
    end;
  end;
end;

procedure TLspProjectSbomTests.NoProjectIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('', 'Release', 'Win32', '', False).Free;
    end, EJsonRpcError);
end;

procedure TLspProjectSbomTests.UnknownFormatIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run(cProject, '', '', 'xml', False).Free;
    end, EJsonRpcError);
end;

procedure TLspProjectSbomTests.HostFailureIsInvalidParams;
var
  mArguments: TJSONArray;
begin
  GHostError := 'Projekt ist nicht geladen.';
  mArguments := Arguments(cProject, '', '', '', False);
  try
    try
      TLspProjectSbom.Run(mArguments, Host, Reader).Free;
      Assert.Fail('EJsonRpcError erwartet');
    except
      on E: EJsonRpcError do
      begin
        Assert.AreEqual('Projekt ist nicht geladen.', E.Message);
      end;
    end;
  finally
    mArguments.Free;
    GHostError := '';
  end;
end;

end.
