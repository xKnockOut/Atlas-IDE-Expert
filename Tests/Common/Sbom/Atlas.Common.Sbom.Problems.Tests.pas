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
  end;

implementation

uses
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

end.
