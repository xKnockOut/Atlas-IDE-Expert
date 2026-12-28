/// <summary>Findet zu einem Unit-Namen die Quelldatei in der Suchreihenfolge des Compilers.</summary>
/// <remarks>
/// Findet zu einem Unit-Namen die Quelldatei, so wie der Compiler sucht:
///
///   1. Units, die im Projekt mit Pfad eingetragen sind
///   2. Ordner der verwendenden Datei, dann Projektordner
///   3. Suchpfade des Projekts, dann Bibliotheks- und Quellpfade der Installation
///
/// In jedem Ordner wird zuerst der Name selbst gesucht, danach mit jedem
/// Unit-Namespace als Präfix (SysUtils → System.SysUtils), für einen Unit-Alias
/// danach seine Unit (WinTypes → Winapi.Windows). Ergebnisse werden
/// zwischengespeichert; Invalidate leert den Speicher, z. B. nach
/// Dateiänderungen. Die Klasse ist threadsicher.
///
/// Mit ListUnits wird jeder Ordner einmal aufgelistet statt für jeden Namen und
/// Namespace einzeln nach Dateien zu fragen: Bei Hunderten Suchordnern kostete
/// das Auflösen beim Start sonst über 10 s je Projekt.</remarks>
unit Atlas.Common.Projects.UnitResolver;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.UnitAliases;

type
  TUnitResolver = class
  private
    FProject: TProjectInfo;
    // Unit-Aliase des Projekts samt Vorgaben von Delphi; nach dem Konstruktor nur gelesen.
    FAliases: TArray<TUnitAlias>;
    FDirectories: TArray<string>;
    FFileExists: TFunc<string, Boolean>;
    FCache: TDictionary<string, string>;
    FLock: TObject;
    FListUnits: TFunc<string, TArray<string>>;
    // Ordner (klein) -> Dateiname ohne Endung (klein) -> Pfad. Unter FLock.
    FListings: TObjectDictionary<string, TDictionary<string, string>>;
    /// <summary>Pfad von AName.pas in ADirectory, über die Auflistung oder FFileExists.</summary>
    function FileIn(const ADirectory, AName: string; out APath: string): Boolean;
    /// <summary>Pfad der ersten Form aus ANames, die als .pas in ADirectory liegt.</summary>
    function FileInAny(const ADirectory: string; const ANames: TArray<string>; out APath: string): Boolean;
    /// <summary>Formen des Namens: AUnitName, mit jedem Namensraum davor, dann das Alias-Ziel ebenso.</summary>
    function Candidates(const AUnitName: string): TArray<string>;
    /// <summary>Datei der Unit ohne Zwischenspeicher: Projekt-Units, dann AFromDirectory, dann die Such- und
    /// Bibliotheksordner; '' ohne Treffer.</summary>
    function Search(const AUnitName, AFromDirectory: string): string;
  public
    /// <summary>
    /// ALibraryPaths: Bibliotheks- und Quellpfade der Installation in Suchreihenfolge.
    /// AFileExists: Prüfung auf vorhandene Dateien (in Tests vorgegeben).
    /// </summary>
    constructor Create(const AProject: TProjectInfo; const ALibraryPaths: TArray<string>;
      const AFileExists: TFunc<string, Boolean>);
    destructor Destroy; override;
    /// <summary>Absoluter Pfad der .pas-Datei oder '' wenn nicht gefunden.</summary>
    function Resolve(const AUnitName, AFromDirectory: string): string; overload;
    /// <summary>Wie oben ohne Ausgangsordner (AFromDirectory = '').</summary>
    function Resolve(const AUnitName: string): string; overload;
    /// <summary>Pfad der übersetzten Unit (.dcu) in den Such- und Bibliotheksordnern, so wie Resolve nach Namen,
    /// Namespaces und Alias sucht; '' ohne. Für den Grund „nur kompiliert vorhanden“ (#2993), wenn Resolve nichts
    /// findet; nicht zwischengespeichert.</summary>
    function CompiledUnit(const AUnitName: string): string;
    /// <summary>Vergisst gefundene Pfade und Ordnerlisten (nach Änderungen im Dateisystem).</summary>
    procedure Invalidate;
    /// <summary>Optional: alle .pas-Dateien eines Ordners (vollständige Pfade). Gesetzt, ersetzt es
    /// die Einzelabfragen per FileExists.</summary>
    property ListUnits: TFunc<string, TArray<string>> read FListUnits write FListUnits;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Common.Projects.Paths;

{ TUnitResolver }

constructor TUnitResolver.Create(const AProject: TProjectInfo; const ALibraryPaths: TArray<string>;
  const AFileExists: TFunc<string, Boolean>);
var
  mDirectories: TList<string>;
  mDirectory: string;
begin
  inherited Create;
  FProject := AProject;
  FAliases := TUnitAliases.OfProject(AProject);
  FFileExists := AFileExists;
  FCache := TDictionary<string, string>.Create;
  FLock := TObject.Create;
  FListings := TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  mDirectories := TList<string>.Create;
  try
    if AProject.FileName <> '' then
    begin
      mDirectories.Add(TProjectPaths.DirectoryOf(AProject.FileName));
    end;
    for mDirectory in AProject.SearchPaths do
    begin
      mDirectories.Add(mDirectory);
    end;
    for mDirectory in ALibraryPaths do
    begin
      mDirectories.Add(mDirectory);
    end;
    FDirectories := mDirectories.ToArray;
  finally
    mDirectories.Free;
  end;
end;

destructor TUnitResolver.Destroy;
begin
  FListings.Free;
  FLock.Free;
  FCache.Free;
  inherited;
end;

function TUnitResolver.FileIn(const ADirectory, AName: string; out APath: string): Boolean;
var
  mKey, mFileName: string;
  mListing: TDictionary<string, string>;
begin
  if not Assigned(FListUnits) then
  begin
    APath := TProjectPaths.Combine(ADirectory, AName + '.pas');
    Exit(FFileExists(APath));
  end;
  mKey := TPathKeys.KeyOf(ADirectory);
  TMonitor.Enter(FLock);
  try
    if not FListings.TryGetValue(mKey, mListing) then
    begin
      mListing := TDictionary<string, string>.Create;
      for mFileName in FListUnits(ADirectory) do
      begin
        mListing.AddOrSetValue(LowerCase(ChangeFileExt(ExtractFileName(mFileName), '')), mFileName);
      end;
      FListings.Add(mKey, mListing);
    end;
    Result := mListing.TryGetValue(LowerCase(AName), APath);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TUnitResolver.FileInAny(const ADirectory: string; const ANames: TArray<string>; out APath: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in ANames do
  begin
    if FileIn(ADirectory, mName, APath) then
    begin
      Exit(True);
    end;
  end;
end;

function TUnitResolver.Candidates(const AUnitName: string): TArray<string>;
var
  mNames: TList<string>;
  mNamespace, mTarget: string;
begin
  mNames := TList<string>.Create;
  try
    mNames.Add(AUnitName);
    for mNamespace in FProject.Namespaces do
    begin
      mNames.Add(mNamespace + '.' + AUnitName);
    end;
    if TUnitAliases.Target(FAliases, AUnitName, mTarget) then
    begin
      mNames.Add(mTarget);
      for mNamespace in FProject.Namespaces do
      begin
        mNames.Add(mNamespace + '.' + mTarget);
      end;
    end;
    Result := mNames.ToArray;
  finally
    mNames.Free;
  end;
end;

function TUnitResolver.Search(const AUnitName, AFromDirectory: string): string;
var
  mUnit: TProjectUnit;
  mNames: TArray<string>;
  mName, mDirectory: string;
begin
  mNames := Candidates(AUnitName);
  for mName in mNames do
  begin
    for mUnit in FProject.Units do
    begin
      if SameText(mUnit.Name, mName) then
      begin
        Exit(mUnit.FileName);
      end;
    end;
  end;
  if (AFromDirectory <> '') and FileInAny(AFromDirectory, mNames, Result) then
  begin
    Exit;
  end;
  for mDirectory in FDirectories do
  begin
    if FileInAny(mDirectory, mNames, Result) then
    begin
      Exit;
    end;
  end;
  Result := '';
end;

function TUnitResolver.Resolve(const AUnitName, AFromDirectory: string): string;
var
  mKey: string;
begin
  if Trim(AUnitName) = '' then
  begin
    Exit('');
  end;
  mKey := LowerCase(AUnitName) + '|' + TPathKeys.KeyOf(AFromDirectory);
  TMonitor.Enter(FLock);
  try
    if FCache.TryGetValue(mKey, Result) then
    begin
      Exit;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  Result := Search(Trim(AUnitName), AFromDirectory);
  TMonitor.Enter(FLock);
  try
    FCache.AddOrSetValue(mKey, Result);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TUnitResolver.Resolve(const AUnitName: string): string;
begin
  Result := Resolve(AUnitName, '');
end;

function TUnitResolver.CompiledUnit(const AUnitName: string): string;
var
  mNames: TArray<string>;
  mName, mDirectory: string;
begin
  Result := '';
  if Trim(AUnitName) = '' then
  begin
    Exit;
  end;
  mNames := Candidates(Trim(AUnitName));
  for mDirectory in FDirectories do
  begin
    for mName in mNames do
    begin
      Result := TProjectPaths.Combine(mDirectory, mName + '.dcu');
      if FFileExists(Result) then
      begin
        Exit;
      end;
    end;
  end;
  Result := '';
end;

procedure TUnitResolver.Invalidate;
begin
  TMonitor.Enter(FLock);
  try
    FCache.Clear;
    FListings.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
