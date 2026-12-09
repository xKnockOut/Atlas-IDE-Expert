unit Rules.Builtin.SbomComponents.Tests;

// Tests der Regel sbom-component-incomplete (#3614): Hinweis am Eintrag der .dpr, über den das Programm die
// Bibliothek zuerst erreicht (kürzeste Kette, bei Gleichstand der erste Eintrag), Meldung je nachdem, was fehlt,
// Korrektur „In atlas.json ergänzen“, Schweigen ohne Dienst, live, ohne fertigen Index und ohne Bibliotheken.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomComponentsRuleTests = class
  public
    [Test]
    procedure ReportsAtTheEntryThatReachesTheLibrary;
    [Test]
    procedure FirstEntryWinsWhenSeveralReachTheLibrary;
    [Test]
    procedure EachLibraryGetsItsOwnEntry;
    [Test]
    procedure LibraryNotReachedIsReportedAtTheProgramName;
    [Test]
    procedure MessageNamesWhatIsMissing;
    [Test]
    procedure FixAddsEntryToAtlasJson;
    [Test]
    procedure NoFixWithoutAtlasJson;
    [Test]
    procedure SilentWithoutServiceLiveOrIndex;
    [Test]
    procedure SilentWhenAllLibrariesAreComplete;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Builtin.ProjectUnits.Tests,
  Rules.Builtin.ProjectFiles.Tests,
  Rules.Builtin.SbomComponents,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits;

type
  /// <summary>Dienst mit festen Bibliotheken.</summary>
  TFixedLibraries = class(TInterfacedObject, ICheckLibraries)
  private
    FLibraries: TArray<TCheckLibrary>;
  public
    constructor Create(const ALibraries: TArray<TCheckLibrary>);
    function Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
  end;

constructor TFixedLibraries.Create(const ALibraries: TArray<TCheckLibrary>);
begin
  inherited Create;
  FLibraries := ALibraries;
end;

function TFixedLibraries.Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
begin
  Result := FLibraries;
end;

function LibraryOf(const AName, AFolder, AVersion, ALicense, ALicenseFile: string): TCheckLibrary;
begin
  Result := Default(TCheckLibrary);
  Result.Name := AName;
  Result.Folder := AFolder;
  Result.UnitCount := 2;
  Result.Version := AVersion;
  Result.License := ALicense;
  Result.LicenseFile := ALicenseFile;
end;

function ZeosLib: TCheckLibrary;
begin
  Result := LibraryOf('ZeosLib', 'C:\Lib', '', 'LGPL-2.1-only', 'COPYING');
end;

/// <summary>Läuft die Regel mit dem Dienst ALibraries (nil = ohne) über die Kasse.dpr mit den Kanten AEdges und dem
/// Text ASettings als atlas.json ('' = keine).</summary>
function Run(const ALibraries: ICheckLibraries; const AEdges: TArray<string>; const ASettings: string;
  AComplete, ALive: Boolean): TArray<TRuleFinding>;
var
  mFiles: TGraphFiles;
begin
  mFiles := TGraphFiles.Create(AEdges, AComplete);
  if ASettings <> '' then
  begin
    mFiles.Texts := TArray<string>.Create('atlas.json=' + ASettings);
  end;
  Result := RunRulesWith(TArray<IRule>.Create(TSbomComponentIncompleteRule.Create), cProgram, 'Kasse.dpr',
    KasseProject(cHaupt), mFiles, ALive,
    procedure(var AContext: TRuleContext)
    begin
      AContext.Libraries := ALibraries;
    end);
end;

function Fixed(const ALibraries: TArray<TCheckLibrary>): ICheckLibraries;
begin
  Result := TFixedLibraries.Create(ALibraries);
end;

procedure TSbomComponentsRuleTests.ReportsAtTheEntryThatReachesTheLibrary;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := Run(Fixed([ZeosLib]), TArray<string>.Create('Haupt -> Lib.Werkzeug', 'Lib.Werkzeug -> Lib.Basis'), '',
    True, False);
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(1, Integer(Length(mFindings)), mText);
  Assert.AreEqual('3:2 Bibliothek "ZeosLib" (C:\Lib, 2 verwendete Units) hat keine Version. ' +
    'Lizenz gefunden: LGPL-2.1-only (COPYING). Unter sbom.components in atlas.json ergänzen.|', mText);
  Assert.AreEqual(cSbomComponentIncompleteRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
end;

procedure TSbomComponentsRuleTests.FirstEntryWinsWhenSeveralReachTheLibrary;
var
  mText: string;
begin
  mText := TRuleAssert.PositionMessages(Run(Fixed([ZeosLib]), TArray<string>.Create('Haupt -> Lib.Werkzeug',
    'Vcl.Forms -> Lib.Basis'), '', True, False));
  Assert.IsTrue(mText.StartsWith('2:2 '), 'Vcl.Forms ist der erste Eintrag der .dpr: ' + mText);
end;

procedure TSbomComponentsRuleTests.EachLibraryGetsItsOwnEntry;
var
  mText: string;
begin
  mText := TRuleAssert.PositionMessages(Run(Fixed([ZeosLib, LibraryOf('Spring', 'C:\Lib2', '', '', '')]),
    TArray<string>.Create('Vcl.Forms -> Lib.Basis', 'Haupt -> Lib2.Zeug'), '', True, False));
  Assert.IsTrue(mText.Contains('2:2 Bibliothek "ZeosLib"'), mText);
  Assert.IsTrue(mText.Contains('3:2 Bibliothek "Spring"'), mText);
end;

procedure TSbomComponentsRuleTests.LibraryNotReachedIsReportedAtTheProgramName;
var
  mText: string;
begin
  // Der Index kennt den Weg nicht (etwa ein inaktiver {$IFDEF}-Zweig): Der Hinweis steht am Programmnamen.
  mText := TRuleAssert.PositionMessages(Run(Fixed([ZeosLib]), TArray<string>.Create('Haupt -> Kunden'), '', True,
    False));
  Assert.IsTrue(mText.StartsWith('0:8 Bibliothek "ZeosLib"'), mText);
end;

procedure TSbomComponentsRuleTests.MessageNamesWhatIsMissing;
var
  mText: string;
begin
  mText := TRuleAssert.PositionMessages(Run(Fixed([LibraryOf('A', 'C:\Lib', '1.0', '', '')]),
    TArray<string>.Create('Haupt -> Lib.Werkzeug'), '', True, False));
  Assert.AreEqual('3:2 Bibliothek "A" (C:\Lib, 2 verwendete Units) hat keine Lizenz. ' +
    'Unter sbom.components in atlas.json ergänzen.|', mText);
  mText := TRuleAssert.PositionMessages(Run(Fixed([LibraryOf('A', 'C:\Lib', '', '', '')]),
    TArray<string>.Create('Haupt -> Lib.Werkzeug'), '', True, False));
  Assert.AreEqual('3:2 Bibliothek "A" (C:\Lib, 2 verwendete Units) hat weder Version noch Lizenz. ' +
    'Unter sbom.components in atlas.json ergänzen.|', mText);
  mText := TRuleAssert.PositionMessages(Run(Fixed([LibraryOf('A', 'C:\Lib', '', 'MIT', '')]),
    TArray<string>.Create('Haupt -> Lib.Werkzeug'), '', True, False));
  Assert.IsTrue(mText.Contains('hat keine Version. Lizenz: MIT. Unter'), 'Lizenz ohne Datei (eingetragen): ' + mText);
end;

procedure TSbomComponentsRuleTests.FixAddsEntryToAtlasJson;
const
  cSettings = '{"delphiVersion": "37.0"}';
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
  mEntries: TArray<TSbomComponentSetting>;
begin
  mFindings := Run(Fixed([ZeosLib]), TArray<string>.Create('Haupt -> Lib.Werkzeug'), cSettings, True, False);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('In atlas.json ergänzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual('C:\P\atlas.json', mFindings[0].Fixes[0].FileName);
  Assert.IsFalse(mFindings[0].Fixes[0].Safe, 'ergänzt eine Datei, die der Nutzer ausfüllt');
  mText := TTestEdits.Apply(cSettings, mFindings[0].Fixes[0].Edits);
  mEntries := SettingsOf(mText).SbomComponents;
  Assert.AreEqual(1, Integer(Length(mEntries)), mText);
  Assert.AreEqual('C:\Lib', mEntries[0].Match);
  Assert.AreEqual('ZeosLib', mEntries[0].Name);
  Assert.AreEqual('', mEntries[0].Version, 'Fehlendes bleibt leer zum Ausfüllen');
  Assert.AreEqual('LGPL-2.1-only', mEntries[0].License);
  Assert.IsTrue(mText.Contains('"version": ""'), mText);
end;

procedure TSbomComponentsRuleTests.NoFixWithoutAtlasJson;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Fixed([ZeosLib]), TArray<string>.Create('Haupt -> Lib.Werkzeug'), '', True, False);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)), 'ohne atlas.json keine Korrektur');
  mFindings := Run(Fixed([ZeosLib]), TArray<string>.Create('Haupt -> Lib.Werkzeug'), '{"sbom": 3}', True, False);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)), 'sbom ist kein Objekt');
end;

procedure TSbomComponentsRuleTests.SilentWithoutServiceLiveOrIndex;
var
  mEdges: TArray<string>;
begin
  mEdges := TArray<string>.Create('Haupt -> Lib.Werkzeug');
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(nil, mEdges, '', True, False)), 'ohne Dienst');
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(Fixed([ZeosLib]), mEdges, '', True, True)), 'live');
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(Fixed([ZeosLib]), mEdges, '', False, False)),
    'Index noch nicht fertig');
end;

procedure TSbomComponentsRuleTests.SilentWhenAllLibrariesAreComplete;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(Fixed(nil), TArray<string>.Create('Haupt -> Lib.Werkzeug'), '',
    True, False)));
end;

procedure TSbomComponentsRuleTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cSbomComponentIncompleteRuleId));
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomComponentsRuleTests);

end.
