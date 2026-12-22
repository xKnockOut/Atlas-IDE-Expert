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
    /// AListings in AFiles. False und leer nach einem Abbruch: ACancelled (nil = nie) wird vor jedem Ordner gefragt.
    /// </summary>
    class function Build(const ASetup: TUnitLookupSetup; AListings: TUnitFolderListings;
      const ACancelled: TUnitFilesCancelled; out AFiles: TArray<TUnitFileEntry>): Boolean; static;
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
    /// <summary>nil = nie abbrechen.</summary>
    AskCancelled: TUnitFilesCancelled;
    /// <summary>Abgebrochen; die Einträge sind unvollständig.</summary>
    Cancelled: Boolean;
    /// <summary>Nimmt die Dateien AFiles aus einem Ordner der Art AKind auf.</summary>
    procedure Take(const AFiles: TUnitListedFiles; AKind: TCatalogFolderKind);
    /// <summary>Nimmt alle Units der Ordner AFolders auf, bis AskCancelled abbricht.</summary>
    procedure AddFolders(const AFolders: TArray<string>; AKind: TCatalogFolderKind);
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

procedure TCatalogBuilder.AddFolders(const AFolders: TArray<string>; AKind: TCatalogFolderKind);
var
  mFolder, mName: string;
  mFiles: TUnitListedFiles;
begin
  for mFolder in AFolders do
  begin
    Cancelled := Cancelled or (Assigned(AskCancelled) and AskCancelled());
    if Cancelled then
    begin
      Exit;
    end;
    for mName in Listings.Names(mFolder) do
    begin
      if Listings.Files(mFolder, mName, mFiles) then
      begin
        Take(mFiles, AKind);
      end;
    end;
  end;
end;

{ TUnitFileCatalog }

class function TUnitFileCatalog.Build(const ASetup: TUnitLookupSetup; AListings: TUnitFolderListings;
  const ACancelled: TUnitFilesCancelled; out AFiles: TArray<TUnitFileEntry>): Boolean;
var
  mBuilder: TCatalogBuilder;
begin
  AFiles := nil;
  mBuilder := Default(TCatalogBuilder);
  mBuilder.Listings := AListings;
  mBuilder.AskCancelled := ACancelled;
  mBuilder.Entries := TList<TUnitFileEntry>.Create;
  mBuilder.Positions := TDictionary<string, Integer>.Create;
  try
    if ASetup.Project.FileName <> '' then
    begin
      mBuilder.AddFolders(TArray<string>.Create(TProjectPaths.DirectoryOf(ASetup.Project.FileName)),
        TCatalogFolderKind.ProjectSources);
    end;
    mBuilder.AddFolders(ASetup.Project.SearchPaths, TCatalogFolderKind.ProjectSources);
    mBuilder.AddFolders(ASetup.LibraryPaths, TCatalogFolderKind.LibraryUnits);
    mBuilder.AddFolders(ASetup.BrowsingPaths, TCatalogFolderKind.BrowsingSources);
    Result := not mBuilder.Cancelled;
    if Result then
    begin
      AFiles := mBuilder.Entries.ToArray;
    end;
  finally
    mBuilder.Positions.Free;
    mBuilder.Entries.Free;
  end;
end;

end.
