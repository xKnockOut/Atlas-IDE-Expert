unit Atlas.Text.PortablePaths.Tests;

// Tests der übertragbaren Pfade (#3337): Variablen wie $(BDS) einsetzen und auflösen (längste Wurzel, ohne
// Groß- und Kleinschreibung, "/" und "\" gleich) und lange Pfade in der Mitte kürzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextPortablePathsTests = class
  public
    /// <summary>Liegen zwei Wurzeln ineinander, gewinnt die längere, unabhängig von der Reihenfolge.</summary>
    [Test]
    procedure CollapseUsesLongestRoot;
    [Test]
    procedure CollapseIgnoresCaseAndSeparators;
    /// <summary>Nur ganze Ordner: C:\Studio\37.01 liegt nicht unter C:\Studio\37.0.</summary>
    [Test]
    procedure CollapseMatchesWholeFoldersOnly;
    [Test]
    procedure CollapseSkipsEmptyValuesAndKeepsOtherPaths;
    [Test]
    procedure ExpandResolvesKnownVariables;
    [Test]
    procedure UnknownVariableNamesTheFirstMissing;
    [Test]
    procedure FromEnvironmentSkipsUnsetVariables;
    [Test]
    procedure ShortenKeepsShortPaths;
    /// <summary>Laufwerk und erster Ordner vorn, so viele Ordner vor dem Dateinamen wie passen.</summary>
    [Test]
    procedure ShortenKeepsDriveFirstFolderAndTail;
    [Test]
    procedure ShortenKeepsVariableVisible;
    [Test]
    procedure ShortenCutsVeryLongFileNames;
    [Test]
    procedure ShortenKeepsUncShare;
    [Test]
    procedure ShortenKeepsPosixSeparator;
    [Test]
    procedure ResolveStoredPaths;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.PortablePaths;

const
  cBds = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';
  cEllipsis = #$2026;

function Vars(const ANames, AValues: array of string): TArray<TPair<string, string>>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ANames) do
  begin
    Result := Result + [TPair<string, string>.Create(ANames[mIndex], AValues[mIndex])];
  end;
end;

procedure TTextPortablePathsTests.CollapseUsesLongestRoot;
const
  cFile = 'D:\Libs\Spring4D\Source\Base\Spring.pas';
begin
  Assert.AreEqual('$(SPRING)\Source\Base\Spring.pas',
    TPortablePaths.Collapse(cFile, Vars(['LIBS', 'SPRING'], ['D:\Libs', 'D:\Libs\Spring4D'])));
  Assert.AreEqual('$(SPRING)\Source\Base\Spring.pas',
    TPortablePaths.Collapse(cFile, Vars(['SPRING', 'LIBS'], ['D:\Libs\Spring4D', 'D:\Libs'])));
end;

procedure TTextPortablePathsTests.CollapseIgnoresCaseAndSeparators;
begin
  Assert.AreEqual('$(BDS)/source/vcl/Vcl.Controls.pas',
    TPortablePaths.Collapse('c:/program files (x86)/embarcadero/studio/37.0/source/vcl/Vcl.Controls.pas',
    Vars(['BDS'], [cBds + '\'])));
  Assert.AreEqual('$(BDS)\source\rtl\sys\System.pas',
    TPortablePaths.Collapse(cBds + '\source\rtl\sys\System.pas', Vars(['BDS'], [StringReplace(cBds, '\', '/',
    [rfReplaceAll])])));
end;

procedure TTextPortablePathsTests.CollapseMatchesWholeFoldersOnly;
begin
  Assert.AreEqual('C:\Studio\37.01\A.pas', TPortablePaths.Collapse('C:\Studio\37.01\A.pas',
    Vars(['BDS'], ['C:\Studio\37.0'])));
  Assert.AreEqual('$(BDS)', TPortablePaths.Collapse('C:\Studio\37.0', Vars(['BDS'], ['C:\Studio\37.0'])),
    'die Wurzel selbst');
end;

procedure TTextPortablePathsTests.CollapseSkipsEmptyValuesAndKeepsOtherPaths;
begin
  Assert.AreEqual('C:\Projekte\A.pas', TPortablePaths.Collapse('C:\Projekte\A.pas',
    Vars(['LEER', 'BDS'], ['', cBds])));
  Assert.AreEqual('', TPortablePaths.Collapse('', Vars(['BDS'], [cBds])));
  Assert.AreEqual('$(BDS)\A.pas', TPortablePaths.Collapse('$(BDS)\A.pas', Vars(['BDS'], [cBds])),
    'schon eingesetzt');
end;

procedure TTextPortablePathsTests.ExpandResolvesKnownVariables;
begin
  Assert.AreEqual(cBds + '/source/vcl/Vcl.Controls.pas',
    TPortablePaths.Expand('$(bds)/source/vcl/Vcl.Controls.pas', Vars(['BDS'], [cBds])));
  Assert.AreEqual('$(FOO)\A.pas', TPortablePaths.Expand('$(FOO)\A.pas', Vars(['BDS'], [cBds])),
    'unbekannte bleiben stehen');
  Assert.AreEqual('C:\A.pas', TPortablePaths.Expand('C:\A.pas', nil));
end;

procedure TTextPortablePathsTests.UnknownVariableNamesTheFirstMissing;
begin
  Assert.AreEqual('FOO', TPortablePaths.UnknownVariable('$(BDS)\$(FOO)\$(BAR)\A.pas', Vars(['BDS'], [cBds])));
  Assert.AreEqual('', TPortablePaths.UnknownVariable('$(Bds)\A.pas', Vars(['BDS'], [cBds])));
  Assert.AreEqual('', TPortablePaths.UnknownVariable('C:\A$(.pas', nil), 'ohne schließende Klammer');
end;

procedure TTextPortablePathsTests.FromEnvironmentSkipsUnsetVariables;
var
  mVariables: TArray<TPair<string, string>>;
begin
  mVariables := TPortablePaths.FromEnvironment(['ATLAS_GIBT_ES_NICHT_3337', 'PATH']);
  Assert.AreEqual(1, Integer(Length(mVariables)));
  Assert.AreEqual('PATH', mVariables[0].Key);
  Assert.AreEqual(GetEnvironmentVariable('PATH'), mVariables[0].Value);
end;

procedure TTextPortablePathsTests.ShortenKeepsShortPaths;
begin
  Assert.AreEqual('C:\P\Demo.dproj', TPortablePaths.Shorten('C:\P\Demo.dproj', 40));
  Assert.AreEqual('C:\P\Demo.dproj', TPortablePaths.Shorten('C:\P\Demo.dproj', 3), 'zu kleine Länge');
end;

procedure TTextPortablePathsTests.ShortenKeepsDriveFirstFolderAndTail;
var
  mShort: string;
begin
  mShort := TPortablePaths.Shorten('C:\Users\marco\Documents\Embarcadero\Studio\Projekte\Atlas\Demo.dproj', 40);
  Assert.AreEqual('C:\Users\' + cEllipsis + '\Projekte\Atlas\Demo.dproj', mShort);
  // Passt der erste Ordner nicht mehr, bleibt nur das Laufwerk.
  mShort := TPortablePaths.Shorten('C:\Projekte\Atlas-IDE-Expert\Source\Core\Atlas.Core.Notes.Store.pas', 36);
  Assert.AreEqual('C:\' + cEllipsis + '\Core\Atlas.Core.Notes.Store.pas', mShort);
end;

procedure TTextPortablePathsTests.ShortenKeepsVariableVisible;
begin
  Assert.AreEqual('$(BDS)\' + cEllipsis + '\vcl\Vcl.Controls.pas',
    TPortablePaths.Shorten('$(BDS)/source/vcl/Vcl.Controls.pas', 30));
end;

procedure TTextPortablePathsTests.ShortenCutsVeryLongFileNames;
var
  mShort: string;
begin
  mShort := TPortablePaths.Shorten('C:\Ordner\EinSehrLangerProjektnameDerNichtPasst.dproj', 20);
  Assert.AreEqual(20, Integer(Length(mShort)), 'nur das Ende des Namens');
  Assert.AreEqual(cEllipsis + 'DerNichtPasst.dproj', mShort);
end;

procedure TTextPortablePathsTests.ShortenKeepsUncShare;
begin
  Assert.AreEqual('\\server\share\Projekte\' + cEllipsis + '\Kunde.pas',
    TPortablePaths.Shorten('\\server\share\Projekte\Kunden\Verwaltung\Quellen\Kunde.pas', 40));
end;

procedure TTextPortablePathsTests.ResolveStoredPaths;
var
  mFolder: string;
  mUnknown: Boolean;
begin
  mFolder := ExpandFileName('Projekt');
  Assert.AreEqual(ExpandFileName(IncludeTrailingPathDelimiter(mFolder) + 'Source' + PathDelim + 'Kunde.pas'),
    TPortablePaths.Resolve('Source/Kunde.pas', mFolder, nil, mUnknown));
  Assert.IsFalse(mUnknown);
  Assert.AreEqual(PathDelim + 'abs' + PathDelim + 'Kunde.pas', TPortablePaths.Resolve('/abs/Kunde.pas', mFolder, nil,
    mUnknown));
  Assert.AreEqual(StringReplace(cBds, '\', PathDelim, [rfReplaceAll]) + PathDelim + 'source' + PathDelim +
    'Vcl.pas',
    TPortablePaths.Resolve('$(BDS)/source/Vcl.pas', mFolder, Vars(['BDS'], [cBds]), mUnknown));
  Assert.IsFalse(mUnknown);
  Assert.AreEqual('$(BDS)' + PathDelim + 'Vcl.pas', TPortablePaths.Resolve('$(BDS)/Vcl.pas', mFolder, nil, mUnknown));
  Assert.IsTrue(mUnknown);
end;

procedure TTextPortablePathsTests.ShortenKeepsPosixSeparator;
begin
  Assert.AreEqual('/home/' + cEllipsis + '/atlas/Source/Kunde.pas',
    TPortablePaths.Shorten('/home/anna/projekte/atlas/Source/Kunde.pas', 30));
end;

end.
