/// <summary>Katalog der Unit-Dateien für die uses-Vervollständigung (#4019): Unit-Namen aus den Dateinamen der Ordner
/// der Unit-Suche, ohne Parsen.</summary>
/// <remarks>
/// Katalog der Unit-Dateien (#4019) aus den Ordnern, die auch die Unit-Suche (#1016) liest, nicht rekursiv wie der
/// Compiler:
/// - Projektordner und Suchpfade der .dproj: nur .pas (übersetzte Units dort sind Projekt-Units mit Quelltext),
/// - Bibliothekspfade der Installation (aktive Plattform): .pas und .dcu, damit Units ohne Quelltext erscheinen,
/// - Browsing-Pfade der Installation: nur .pas.
/// Jede Unit steht einmal darin; der erste Ordner in dieser Reihenfolge gewinnt, nur eine .dcu ohne Quelltext wird
/// durch eine spätere .pas ersetzt (für den Pfad im Detail). Die Ordnerlisten kommen aus TUnitFolderListings und werden
/// je Ordner einmal gelesen.</remarks>
unit Atlas.Common.Projects.UnitFileCatalog;

interface

uses
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.UnitListings;

type
  TUnitFileCatalog = class
  public
    /// <summary>Unit-Dateien der Ordner aus ASetup (Projektordner, Suchpfade, Bibliotheks- und Browsing-Pfade) über
    /// AListings.</summary>
    class function Build(const ASetup: TUnitLookupSetup; AListings: TUnitFolderListings): TArray<TUnitFileEntry>;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Paths;

{$SCOPEDENUMS ON}

type
  /// <summary>Welche Dateien eines Ordners zählen und woher sie stammen.</summary>
  TCatalogFolderKind = (ProjectSources, LibraryUnits, BrowsingSources);

  /// <summary>Sammelt die Einträge, je Unit-Name (klein) einmal.</summary>
  TCatalogBuilder = record
    Entries: TList<TUnitFileEntry>;
    // Unit-Name (klein) -> Stelle in Entries.
    Positions: TDictionary<string, Integer>;
    Listings: TUnitFolderListings;
    /// <summary>Nimmt die Dateien AFiles aus einem Ordner der Art AKind auf.</summary>
    procedure Take(const AFiles: TUnitListedFiles; AKind: TCatalogFolderKind);
    /// <summary>Nimmt alle Units in AFolder auf.</summary>
    procedure AddFolder(const AFolder: string; AKind: TCatalogFolderKind);
  end;

{ TCatalogBuilder }

procedure TCatalogBuilder.Take(const AFiles: TUnitListedFiles; AKind: TCatalogFolderKind);
var
  mEntry: TUnitFileEntry;
  mFileName, mKey: string;
  mPosition: Integer;
begin
  mFileName := AFiles.Source;
  if (mFileName = '') and (AKind = TCatalogFolderKind.LibraryUnits) then
  begin
    mFileName := AFiles.Compiled;
  end;
  if mFileName = '' then
  begin
    Exit;
  end;
  mKey := LowerCase(AFiles.Name);
  if Positions.TryGetValue(mKey, mPosition) then
  begin
    // Nur eine .dcu ohne Quelltext weicht einer späteren .pas: Das Detail zeigt dann den Quelltext.
    mEntry := Entries[mPosition];
    if (AFiles.Source <> '') and SameText(TProjectPaths.Extension(mEntry.FileName), '.dcu') then
    begin
      mEntry.FileName := AFiles.Source;
      Entries[mPosition] := mEntry;
    end;
    Exit;
  end;
  mEntry.UnitName := AFiles.Name;
  mEntry.FileName := mFileName;
  mEntry.Library_ := AKind <> TCatalogFolderKind.ProjectSources;
  Positions.Add(mKey, Entries.Add(mEntry));
end;

procedure TCatalogBuilder.AddFolder(const AFolder: string; AKind: TCatalogFolderKind);
var
  mName: string;
  mFiles: TUnitListedFiles;
begin
  for mName in Listings.Names(AFolder) do
  begin
    if Listings.Files(AFolder, mName, mFiles) then
    begin
      Take(mFiles, AKind);
    end;
  end;
end;

{ TUnitFileCatalog }

class function TUnitFileCatalog.Build(const ASetup: TUnitLookupSetup;
  AListings: TUnitFolderListings): TArray<TUnitFileEntry>;
var
  mBuilder: TCatalogBuilder;
  mFolder: string;
begin
  mBuilder.Listings := AListings;
  mBuilder.Entries := TList<TUnitFileEntry>.Create;
  mBuilder.Positions := TDictionary<string, Integer>.Create;
  try
    if ASetup.Project.FileName <> '' then
    begin
      mBuilder.AddFolder(TProjectPaths.DirectoryOf(ASetup.Project.FileName), TCatalogFolderKind.ProjectSources);
    end;
    for mFolder in ASetup.Project.SearchPaths do
    begin
      mBuilder.AddFolder(mFolder, TCatalogFolderKind.ProjectSources);
    end;
    for mFolder in ASetup.LibraryPaths do
    begin
      mBuilder.AddFolder(mFolder, TCatalogFolderKind.LibraryUnits);
    end;
    for mFolder in ASetup.BrowsingPaths do
    begin
      mBuilder.AddFolder(mFolder, TCatalogFolderKind.BrowsingSources);
    end;
    Result := mBuilder.Entries.ToArray;
  finally
    mBuilder.Positions.Free;
    mBuilder.Entries.Free;
  end;
end;

end.
