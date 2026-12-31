/// <summary>Notizen, Lesezeichen und Issues anderer Module für „Weiterarbeiten“, erreicht nur über ihre Verträge in
/// Base.</summary>
/// <remarks>
/// Notizen und Lesezeichen für den Reiter „Gemerkt“ (#755) kommen vom Modul Lesezeichen (#1456), aktives Issue und
/// Zustand der Issues für den Reiter „Issues“ (#2052) vom Tracker. Gefragt wird bei jedem Aufruf neu (Regel 2): Fehlt
/// ein Modul oder ist es aus, bleibt der Reiter leer. Die übrigen Nachbarn der Seite verbindet
/// Atlas.IDE.Welcome.Shell.Neighbors.</remarks>
unit Atlas.IDE.Welcome.Core.Neighbors;

interface

uses
  Atlas.Plugin.SavedPlaces.Contract,
  Atlas.IDE.Base.Foundation.IssueWork;

type
  /// <summary>Module Lesezeichen und Tracker für „Weiterarbeiten“.</summary>
  TAtlasWelcomeWorkNeighbors = class
  public
    /// <summary>Notizen und Lesezeichen neben AProjects vom Modul Lesezeichen; leer ohne das Modul.</summary>
    class function SavedPlaces(const AProjects: TArray<string>): TAtlasSavedPlaces; static;
    /// <summary>Lesezeichen über das Modul Lesezeichen öffnen (#622); False, wenn es fehlt oder das gerade nicht
    /// kann: dann öffnet die Seite Datei und Zeile selbst.</summary>
    class function OpenBookmark(const AProject, AId: string): Boolean; static;
    /// <summary>Aktives Issue und Zustände vom Tracker (#2052); False ohne das Modul.</summary>
    class function IssueWorkSource(out ASource: IAtlasIssueWorkSource): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

function SavedSource(out ASource: IAtlasSavedPlacesSource): Boolean;
var
  mItem: IInterface;
begin
  ASource := nil;
  Result := False;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasSavedPlacesSource) do
  begin
    if not Result then
    begin
      Result := Supports(mItem, IAtlasSavedPlacesSource, ASource);
    end;
  end;
end;

{ TAtlasWelcomeWorkNeighbors }

class function TAtlasWelcomeWorkNeighbors.SavedPlaces(const AProjects: TArray<string>): TAtlasSavedPlaces;
var
  mSource: IAtlasSavedPlacesSource;
begin
  Result := nil;
  if SavedSource(mSource) then
  begin
    Result := mSource.Places(AProjects);
  end;
end;

class function TAtlasWelcomeWorkNeighbors.OpenBookmark(const AProject, AId: string): Boolean;
var
  mSource: IAtlasSavedPlacesSource;
begin
  Result := SavedSource(mSource) and mSource.OpenBookmark(AProject, AId);
end;

class function TAtlasWelcomeWorkNeighbors.IssueWorkSource(out ASource: IAtlasIssueWorkSource): Boolean;
var
  mItem: IInterface;
begin
  ASource := nil;
  Result := False;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasIssueWorkSource) do
  begin
    if not Result then
    begin
      Result := Supports(mItem, IAtlasIssueWorkSource, ASource);
    end;
  end;
end;

end.
