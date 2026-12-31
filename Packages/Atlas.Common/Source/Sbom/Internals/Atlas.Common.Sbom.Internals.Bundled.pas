/// <summary>Tabelle der mit Delphi mitgelieferten Fremdbibliotheken (DUnitX, Indy, Skia4Delphi, Box2D, DUnit, #3894),
/// die die Stückliste als eigene Komponenten mit eigener Lizenz führt.</summary>
/// <remarks>
/// Mitgelieferte Fremdbibliotheken der Delphi-Installation (#3894): DUnitX, Indy, Skia4Delphi, Box2D (FlatBox2D)
/// und DUnit liegen unter $(BDS), stehen aber unter eigenen Lizenzen. Die Stückliste führt sie deshalb als eigene
/// Komponenten mit eigenem Lieferanten und eigener Lizenz statt unter "Embarcadero". Erkannt werden sie am
/// Unit-Namen (auch ohne Quelltext, z. B. DUnitX nur als DCU in lib\win64\release) und am Pfad unter $(BDS).
/// sbom.components kann die Angaben überschreiben ("match" = Name der Komponente).
///
/// Geprüfte Lizenzen (Lizenzdateien der Projekte, Stand 12/2026):
///   DUnitX       LICENSE.txt im Repository VSoftTechnologies/DUnitX: Apache License 2.0
///   Indy         LICENSE.md im Repository IndySockets/Indy: wahlweise Indy Modified BSD License oder MPL 1.1
///   Skia4Delphi  LICENSE im Repository skia4delphi/skia4delphi: MIT; die enthaltene Skia-Bibliothek von Google:
///                BSD-3-Clause
///   Box2D        LICENSE von Box2D 2.4.1 (Grundlage von FlatBox2D seit Delphi 10.4): MIT
///   DUnit        Kopf der Quelltexte (TestFramework.pas): Mozilla Public License 1.1</remarks>
unit Atlas.Common.Sbom.Internals.Bundled;

interface

type
  TSbomBundledLibrary = record
    /// <summary>Name der Komponente (zugleich Bibliotheksgruppe der Unit).</summary>
    Name: string;
    Supplier: string;
    /// <summary>SPDX-Ausdruck der Lizenz.</summary>
    License: string;
  end;

  TSbomBundled = class
  public const
    cDUnitX = 'DUnitX';
    cIndy = 'Indy';
    cSkia = 'Skia4Delphi';
    cBox2D = 'Box2D';
    cDUnit = 'DUnit';
  public
    /// <summary>Mitgelieferte Bibliothek der Unit AUnitName; '' bei anderen Namen.</summary>
    class function OfUnit(const AUnitName: string): string; static;
    /// <summary>Mitgelieferte Bibliothek nach dem Pfad unter $(BDS) (source\Indy10\…); '' bei anderen Pfaden.
    /// </summary>
    class function OfInstallPath(const AInstallPath: string): string; static;
    /// <summary>Angaben zur Bibliothek AName; False, wenn AName keine mitgelieferte Fremdbibliothek ist.</summary>
    class function Find(const AName: string; out ALibrary: TSbomBundledLibrary): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

type
  TBundledEntry = record
    Name: string;
    Supplier: string;
    License: string;
    /// <summary>Anfänge der Unit-Namen, durch | getrennt.</summary>
    Prefixes: string;
    /// <summary>Ganze Unit-Namen, durch | getrennt.</summary>
    Units: string;
    /// <summary>Ordner im Pfad unter $(BDS) (klein, mit \ davor), durch | getrennt.</summary>
    Folders: string;
  end;

const
  // Indy steht wahlweise unter seiner BSD-Variante oder MPL-1.1. Die Variante steht nicht in der SPDX-Liste, deshalb
  // ein LicenseRef; der SPDX-Writer gibt die Definition dazu aus (W-10).
  // DUnitX vor DUnit: "\dunit\" trifft "\dunitx\" nicht, die Reihenfolge hält es trotzdem eindeutig.
  cLibraries: array[0..4] of TBundledEntry = (
    (Name: TSbomBundled.cDUnitX; Supplier: 'VSoft Technologies'; License: 'Apache-2.0'; Prefixes: 'DUnitX.';
      Units: 'DUnitX'; Folders: '\dunitx\'),
    (Name: TSbomBundled.cIndy; Supplier: 'Indy Pit Crew'; License: 'LicenseRef-IndyBSD OR MPL-1.1'; // german-ok: SPDX-Ausdruck
      Prefixes: ''; Units: ''; Folders: '\indy'),
    (Name: TSbomBundled.cSkia; Supplier: 'Skia4Delphi'; License: 'MIT AND BSD-3-Clause'; // german-ok: SPDX-Ausdruck
      Prefixes: 'Skia.|System.Skia|FMX.Skia|Vcl.Skia'; Units: 'Skia'; Folders: '\skia\'),
    (Name: TSbomBundled.cBox2D; Supplier: 'Erin Catto'; License: 'MIT'; Prefixes: 'Box2D.'; Units: 'Box2D';
      Folders: '\flatbox2d\|\box2d\'),
    (Name: TSbomBundled.cDUnit; Supplier: 'DUnit'; License: 'MPL-1.1'; Prefixes: '';
      Units: 'TestFramework|TestExtensions|GUITestRunner|TextTestRunner|GUITesting|DUnitConsts';
      Folders: '\dunit\'));

/// <summary>Indy ohne Namensraum: Id gefolgt von einem Großbuchstaben (IdHTTP, IdGlobal).</summary>
function IsIndyName(const AName: string): Boolean;
begin
  Result := (Length(AName) > 2) and StartsStr('Id', AName) and CharInSet(AName[3], ['A'..'Z']) and
    (Pos('.', AName) = 0);
end;

function MatchesEntry(const AEntry: TBundledEntry; const AUnitName: string): Boolean;
var
  mPrefix: string;
begin
  Result := MatchText(AUnitName, AEntry.Units.Split(['|']));
  for mPrefix in AEntry.Prefixes.Split(['|']) do
  begin
    Result := Result or ((mPrefix <> '') and StartsText(mPrefix, AUnitName));
  end;
end;

{ TSbomBundled }

class function TSbomBundled.OfUnit(const AUnitName: string): string;
var
  mEntry: TBundledEntry;
begin
  Result := '';
  if IsIndyName(AUnitName) then
  begin
    Exit(cIndy);
  end;
  for mEntry in cLibraries do
  begin
    if MatchesEntry(mEntry, AUnitName) then
    begin
      Exit(mEntry.Name);
    end;
  end;
end;

class function TSbomBundled.OfInstallPath(const AInstallPath: string): string;
var
  mPath, mFolder: string;
  mEntry: TBundledEntry;
begin
  Result := '';
  mPath := '\' + LowerCase(AInstallPath.Replace('/', '\'));
  for mEntry in cLibraries do
  begin
    for mFolder in mEntry.Folders.Split(['|']) do
    begin
      if Pos(mFolder, mPath) > 0 then
      begin
        Exit(mEntry.Name);
      end;
    end;
  end;
end;

class function TSbomBundled.Find(const AName: string; out ALibrary: TSbomBundledLibrary): Boolean;
var
  mEntry: TBundledEntry;
begin
  ALibrary := Default(TSbomBundledLibrary);
  for mEntry in cLibraries do
  begin
    if SameText(mEntry.Name, AName) then
    begin
      ALibrary.Name := mEntry.Name;
      ALibrary.Supplier := mEntry.Supplier;
      ALibrary.License := mEntry.License;
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
