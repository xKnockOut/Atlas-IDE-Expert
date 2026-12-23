unit Atlas.Common.Sbom.Problems.Tests;

// Tests der Befunde an den Bibliotheken einer Stückliste (#3617, Atlas.Common.Sbom.Problems): fehlende Version,
// fehlende Lizenz und die Stufe nach sbom.licenses.deny und .review. Nur Bibliotheken zählen; die Reihenfolge folgt
// den Komponenten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomProblemsTests = class
  public
    /// <summary>Eine vollständige, erlaubte Bibliothek gibt keinen Befund.</summary>
    [Test]
    procedure CompleteLibraryGivesNothing;
    /// <summary>Fehlen Version und Lizenz, gibt es zwei Befunde in dieser Reihenfolge.</summary>
    [Test]
    procedure MissingVersionAndLicenseAreTwoProblems;
    /// <summary>Eine verbotene Lizenz nennt die Kennung und das Muster, das sie trifft.</summary>
    [Test]
    procedure DeniedLicenseNamesIdAndPattern;
    /// <summary>Eine Lizenz zur Prüfung ist ein eigener Befund, deny geht vor review.</summary>
    [Test]
    procedure ReviewLicenseIsItsOwnProblemAndDenyWins;
    /// <summary>Bei OR darf man wählen: Die mildeste Alternative entscheidet.</summary>
    [Test]
    procedure OrExpressionTakesTheMildestAlternative;
    /// <summary>Installation, Projektgruppe und Laufzeitdateien zählen nicht.</summary>
    [Test]
    procedure OnlyLibrariesCount;
    /// <summary>Die Befunde folgen der Reihenfolge der Komponenten, je Bibliothek Version vor Lizenz.</summary>
    [Test]
    procedure ProblemsFollowTheComponentOrder;
    /// <summary>Eine Komponente mit Schwachstellen oder ohne Updates gibt einen Befund mit der Meldung der Regel; die
    /// Laufzeitdatei nennt die ladende Unit statt eines Ordners.</summary>
    [Test]
    procedure KnownVulnerabilityIsAProblem;
    /// <summary>Zwei Dateien desselben Pakets (libssl und libcrypto) an derselben Stelle geben einen Befund mit beiden
    /// Namen.</summary>
    [Test]
    procedure FilesOfOnePackageAreOneProblem;
    /// <summary>Blieb eine Komponente ohne Antwort, steht der Grund einmal am Ende.</summary>
    [Test]
    procedure MissingAnswersAreOneProblem;
    /// <summary>Ohne Abgleich und ohne Treffer gibt es keinen Befund.</summary>
    [Test]
    procedure NoFindingGivesNoProblem;
    /// <summary>Kam keine neue Antwort und gilt eine alte ohne Treffer, steht das wie ein Ausfall am Ende.</summary>
    [Test]
    procedure OldAnswerIsAProblem;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Problems;

function Component(AKind: TSbomComponentKind; const AName, AVersion, ALicense: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := AKind;
  Result.Name := AName;
  Result.Version := AVersion;
  Result.LicenseId := ALicense;
  Result.Folder := 'C:\Lib\' + AName;
end;

function DocumentOf(const AComponents: TArray<TSbomComponent>): TSbomDocument;
begin
  Result := Default(TSbomDocument);
  Result.Components := AComponents;
end;

function ProblemsOf(const AComponents: TArray<TSbomComponent>; const ADeny, AReview: TArray<string>):
  TArray<TSbomProblem>;
begin
  Result := TSbomProblems.Find(DocumentOf(AComponents), ADeny, AReview);
end;

/// <summary>Bericht mit den Einträgen AChecks.</summary>
function ReportOf(const AChecks: TArray<TSbomComponentCheck>): TSbomVulnerabilityReport;
begin
  Result := Default(TSbomVulnerabilityReport);
  Result.Done := True;
  Result.Checks := AChecks;
end;

/// <summary>Abgefragte Komponente AName 1.0 an APlace mit der Schwachstelle AVulnerability ('' = keine).</summary>
function CheckOf(const AName, APlace, AVulnerability: string): TSbomComponentCheck;
var
  mVuln: TSbomVulnerability;
begin
  Result := Default(TSbomComponentCheck);
  Result.Component := AName;
  Result.ComponentVersion := '1.0';
  Result.Place := APlace;
  Result.Package.Purl := 'pkg:npm/' + AName + '@1.0';
  if AVulnerability <> '' then
  begin
    mVuln := Default(TSbomVulnerability);
    mVuln.Id := AVulnerability;
    mVuln.Severity := TSbomSeverity.High;
    Result.Vulnerabilities := [mVuln];
  end;
end;

/// <summary>Komponente AName, zu der keine Antwort kam.</summary>
function FailedCheck(const AName: string): TSbomComponentCheck;
begin
  Result := CheckOf(AName, 'C:\Lib\' + AName, '');
  Result.State := TSbomCheckState.Failed;
  Result.Error := 'OSV.dev nicht erreichbar: Zeit';
end;

{ TSbomProblemsTests }

procedure TSbomProblemsTests.CompleteLibraryGivesNothing;
begin
  Assert.AreEqual(0, Integer(Length(ProblemsOf([Component(TSbomComponentKind.Library_, 'Spring', '2.0.1',
    'Apache-2.0')], ['GPL-*'], nil))));
end;

procedure TSbomProblemsTests.MissingVersionAndLicenseAreTwoProblems;
var
  mProblems: TArray<TSbomProblem>;
begin
  mProblems := ProblemsOf([Component(TSbomComponentKind.Library_, 'ZeosLib', '', '')], nil, nil);
  Assert.AreEqual(2, Integer(Length(mProblems)));
  Assert.AreEqual(Ord(TSbomProblemKind.VersionMissing), Ord(mProblems[0].Kind));
  Assert.AreEqual(Ord(TSbomProblemKind.LicenseMissing), Ord(mProblems[1].Kind));
  Assert.AreEqual('ZeosLib', mProblems[0].Component);
  Assert.AreEqual('C:\Lib\ZeosLib', mProblems[0].Folder);
  Assert.AreEqual('', mProblems[1].License);
end;

procedure TSbomProblemsTests.DeniedLicenseNamesIdAndPattern;
var
  mProblems: TArray<TSbomProblem>;
begin
  mProblems := ProblemsOf([Component(TSbomComponentKind.Library_, 'QuickChart', '1.0', 'GPL-3.0-only')],
    ['GPL-*'], nil);
  Assert.AreEqual(1, Integer(Length(mProblems)));
  Assert.AreEqual(Ord(TSbomProblemKind.LicenseDenied), Ord(mProblems[0].Kind));
  Assert.AreEqual('GPL-3.0-only', mProblems[0].License);
  Assert.AreEqual('GPL-3.0-only', mProblems[0].LicenseId);
  Assert.AreEqual('GPL-*', mProblems[0].Pattern);
end;

procedure TSbomProblemsTests.ReviewLicenseIsItsOwnProblemAndDenyWins;
var
  mProblems: TArray<TSbomProblem>;
begin
  mProblems := ProblemsOf([Component(TSbomComponentKind.Library_, 'Zeos', '8.0', 'LGPL-2.1-only')], nil,
    ['LGPL-*']);
  Assert.AreEqual(Ord(TSbomProblemKind.LicenseReview), Ord(mProblems[0].Kind));
  Assert.AreEqual('LGPL-*', mProblems[0].Pattern);
  mProblems := ProblemsOf([Component(TSbomComponentKind.Library_, 'Zeos', '8.0', 'LGPL-2.1-only')], ['LGPL-*'],
    ['LGPL-*']);
  Assert.AreEqual(Ord(TSbomProblemKind.LicenseDenied), Ord(mProblems[0].Kind), 'in beiden Listen gilt deny');
end;

procedure TSbomProblemsTests.OrExpressionTakesTheMildestAlternative;
begin
  Assert.AreEqual(0, Integer(Length(ProblemsOf([Component(TSbomComponentKind.Library_, 'Dual', '1', 'MIT OR GPL-3.0-only')],
    ['GPL-*'], nil))), 'MIT darf man wählen');
  Assert.AreEqual(1, Integer(Length(ProblemsOf([Component(TSbomComponentKind.Library_, 'Both', '1',
    'MIT AND GPL-3.0-only')], ['GPL-*'], nil))), 'bei AND gelten alle Teile');
end;

procedure TSbomProblemsTests.OnlyLibrariesCount;
begin
  Assert.AreEqual(0, Integer(Length(ProblemsOf([
    Component(TSbomComponentKind.Installation, 'Delphi RTL', '', ''),
    Component(TSbomComponentKind.GroupPackage, 'Core', '', ''),
    Component(TSbomComponentKind.RuntimeLibrary, 'libssl.dll', '', ''),
    Component(TSbomComponentKind.Application, 'Kasse', '', '')], nil, nil))));
end;

procedure TSbomProblemsTests.ProblemsFollowTheComponentOrder;
var
  mProblems: TArray<TSbomProblem>;
begin
  mProblems := ProblemsOf([
    Component(TSbomComponentKind.Library_, 'A', '', 'MIT'),
    Component(TSbomComponentKind.Library_, 'B', '1', ''),
    Component(TSbomComponentKind.Library_, 'C', '', '')], nil, nil);
  Assert.AreEqual(4, Integer(Length(mProblems)));
  Assert.AreEqual('A', mProblems[0].Component);
  Assert.AreEqual('B', mProblems[1].Component);
  Assert.AreEqual('C', mProblems[2].Component);
  Assert.AreEqual(Ord(TSbomProblemKind.VersionMissing), Ord(mProblems[2].Kind));
  Assert.AreEqual(Ord(TSbomProblemKind.LicenseMissing), Ord(mProblems[3].Kind));
end;

procedure TSbomProblemsTests.KnownVulnerabilityIsAProblem;
var
  mDll: TSbomComponentCheck;
  mProblems: TArray<TSbomProblem>;
begin
  mDll := CheckOf('libeay32.dll', 'C:\Lib\Indy\IdSSLOpenSSLHeaders.pas', '');
  mDll.LoadedBy := 'IdSSLOpenSSLHeaders';
  mDll.EndOfLife.Branch := 'OpenSSL 1.0.2';
  mProblems := TSbomProblems.OfVulnerabilities(ReportOf([CheckOf('Spring', 'C:\Lib\Spring', 'CVE-2026-1'),
    CheckOf('Zeos', 'C:\Lib\Zeos', ''), mDll]));
  Assert.AreEqual(2, Integer(Length(mProblems)), 'Zeos hat keinen Treffer');
  Assert.AreEqual(Ord(TSbomProblemKind.Vulnerability), Ord(mProblems[0].Kind));
  Assert.AreEqual('Spring', mProblems[0].Component);
  Assert.AreEqual('C:\Lib\Spring', mProblems[0].Folder);
  Assert.AreEqual('Spring 1.0 (pkg:npm/Spring@1.0): OSV.dev kennt eine Schwachstelle, Schweregrad hoch: CVE-2026-1.',
    mProblems[0].Detail);
  Assert.AreEqual(Ord(TSbomProblemKind.Vulnerability), Ord(mProblems[1].Kind));
  Assert.AreEqual('IdSSLOpenSSLHeaders', mProblems[1].LoadedBy);
  Assert.AreEqual('', mProblems[1].Folder);
end;

procedure TSbomProblemsTests.FilesOfOnePackageAreOneProblem;
var
  mSsl, mCrypto: TSbomComponentCheck;
  mProblems: TArray<TSbomProblem>;
begin
  mSsl := CheckOf('libssl-3.dll', 'C:\Lib\Ssl.pas', 'CVE-2026-1');
  mCrypto := mSsl;
  mCrypto.Component := 'libcrypto-3.dll';
  mProblems := TSbomProblems.OfVulnerabilities(ReportOf([mSsl, mCrypto]));
  Assert.AreEqual(1, Integer(Length(mProblems)));
  Assert.AreEqual('libssl-3.dll, libcrypto-3.dll', mProblems[0].Component);
end;

procedure TSbomProblemsTests.MissingAnswersAreOneProblem;
var
  mProblems: TArray<TSbomProblem>;
begin
  mProblems := TSbomProblems.OfVulnerabilities(ReportOf([FailedCheck('A'),
    CheckOf('Spring', 'C:\Lib\Spring', 'CVE-2026-1'), FailedCheck('B')]));
  Assert.AreEqual(2, Integer(Length(mProblems)));
  Assert.AreEqual(Ord(TSbomProblemKind.VulnerabilitiesUnchecked), Ord(mProblems[1].Kind));
  Assert.AreEqual('', mProblems[1].Component);
  Assert.AreEqual('OSV.dev nicht erreichbar: Zeit', mProblems[1].Detail);
end;

procedure TSbomProblemsTests.NoFindingGivesNoProblem;
begin
  Assert.AreEqual(0, Integer(Length(TSbomProblems.OfVulnerabilities(Default(TSbomVulnerabilityReport)))));
  Assert.AreEqual(0, Integer(Length(TSbomProblems.OfVulnerabilities(ReportOf([CheckOf('Zeos', 'C:\Lib\Zeos',
    '')])))));
end;

procedure TSbomProblemsTests.OldAnswerIsAProblem;
var
  mOld: TSbomComponentCheck;
  mProblems: TArray<TSbomProblem>;
begin
  mOld := CheckOf('Zeos', 'C:\Lib\Zeos', '');
  mOld.Stale := True;
  mOld.CheckedAt := EncodeDate(2026, 12, 1);
  mOld.Error := 'OSV.dev nicht erreichbar: Zeit';
  mProblems := TSbomProblems.OfVulnerabilities(ReportOf([mOld]));
  Assert.AreEqual(1, Integer(Length(mProblems)));
  Assert.AreEqual(Ord(TSbomProblemKind.VulnerabilitiesUnchecked), Ord(mProblems[0].Kind));
  Assert.AreEqual('Antwort vom 2026-12-01, keine neue: OSV.dev nicht erreichbar: Zeit', mProblems[0].Detail);
end;

end.
