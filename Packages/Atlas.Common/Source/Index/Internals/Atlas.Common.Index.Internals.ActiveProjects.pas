/// <summary>Projekte, die einen gemeinsamen Symbolindex gerade füllen, mit ihren Dateien und Defines (#3983).</summary>
/// <remarks>
/// Alle Projekte einer Gruppe teilen einen Symbolindex, der je Datei nur eine Fassung hält. Wessen Defines für eine
/// Unit gelten, hängt deshalb davon ab, welche Projekte sie enthalten und welche Defines diese gerade benutzen:
///
/// - Wählt ein Projekt eine andere Konfiguration oder Plattform, liest sein Aufbau mit einem neuen
///   Defines-Schlüssel. Fassungen mit dem alten gelten nur weiter, wenn ein anderes Projekt sie noch benutzt
///   (IsUsed); sonst bliebe die mit dem kleineren Schlüssel stehen, obwohl kein Projekt sie mehr übersetzt.
/// - Eine Datei liest nur ein Projekt neu, das sie enthält (Owns); eine, die keines enthält (über uses erreicht), das
///   mit dem Schlüssel ihrer Fassung.
///
/// TIndexBuilder meldet sein Projekt beim Aufbau an (Announce) und bei seiner Freigabe ab (Withdraw); ein Dienst
/// hält seinen Builder, bis der nächste Aufbau ihn ersetzt. Der Index hält die Anmeldungen so lange wie sich selbst
/// (TSymbolIndex implementiert IIndexActiveProjects).</remarks>
unit Atlas.Common.Index.Internals.ActiveProjects;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  /// <summary>Defines je Datei (#647): Dateien unter LibraryRoots (Delphi-Installation) mit LibraryDefines, alle
  /// anderen mit denen des Projekts.</summary>
  TIndexFileDefines = record
    Project: TArray<string>;
    LibraryDefines: TArray<string>;
    LibraryRoots: TArray<string>;
    /// <summary>Defines für AFileName: LibraryDefines unter LibraryRoots, sonst die des Projekts.</summary>
    function DefinesOf(const AFileName: string): TArray<string>;
    /// <summary>Schlüssel der Defines für AFileName (TUnitIndex.DefinesKey).</summary>
    function KeyOf(const AFileName: string): string;
    /// <summary>Schlüssel zu ADefines, unabhängig von der Datei.</summary>
    class function KeyFrom(const ADefines: TArray<string>): string; static;
    /// <summary>Liegt AFileName unter einem der Ordner aus ARoots?</summary>
    class function IsUnder(const AFileName: string; const ARoots: TArray<string>): Boolean; static;
  end;

  /// <summary>Angemeldete Projekte eines Index; threadsicher. Die Methoden rufen den Index nicht auf und dürfen
  /// deshalb unter seiner Sperre laufen.</summary>
  IIndexActiveProjects = interface
    ['{3D0C5B7E-91F4-4A2B-8E63-5A7F1C92D8B4}']
    /// <summary>Meldet das Projekt von AOwner mit seinen Dateien AFiles (Projektdateien und Suchpfade) und Defines
    /// an; eine frühere Anmeldung von AOwner wird ersetzt.</summary>
    procedure Announce(AOwner: TObject; const AFiles: TArray<string>; const ADefines: TIndexFileDefines);
    /// <summary>Meldet das Projekt von AOwner ab; ohne Anmeldung keine Wirkung.</summary>
    procedure Withdraw(AOwner: TObject);
    /// <summary>Enthält das Projekt von AOwner die Datei AFileName (ohne Groß-/Kleinschreibung)?</summary>
    function Owns(AOwner: TObject; const AFileName: string): Boolean;
    /// <summary>Enthält irgendein angemeldetes Projekt die Datei AFileName?</summary>
    function IsOwned(const AFileName: string): Boolean;
    /// <summary>Liest ein angemeldetes Projekt AFileName mit dem Defines-Schlüssel AKey? AOwnersOnly: nur Projekte
    /// zählen, die die Datei enthalten.</summary>
    function IsUsed(const AFileName, AKey: string; AOwnersOnly: Boolean): Boolean;
  end;

  /// <summary>Anmeldungen hinter TSymbolIndex.</summary>
  TIndexActiveProjects = class(TInterfacedObject, IIndexActiveProjects)
  private type
    /// <summary>Ein angemeldetes Projekt; Schlüssel vorab berechnet, weil jede Unit jedes Aufbaus nach ihnen
    /// fragt.</summary>
    TProject = class
    public
      Files: TDictionary<string, Boolean>;
      ProjectKey: string;
      LibraryKey: string;
      LibraryRoots: TArray<string>;
      /// <summary>Projekt mit den Dateien AFiles und den Defines ADefines.</summary>
      constructor Create(const AFiles: TArray<string>; const ADefines: TIndexFileDefines);
      destructor Destroy; override;
      /// <summary>Defines-Schlüssel, mit dem das Projekt AFileName liest.</summary>
      function KeyOf(const AFileName: string): string;
    end;
  private
    FProjects: TObjectDictionary<TObject, TProject>;
    FLock: TObject;
  public
    /// <summary>Ohne angemeldete Projekte.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Announce(AOwner: TObject; const AFiles: TArray<string>; const ADefines: TIndexFileDefines);
    /// <inheritdoc/>
    procedure Withdraw(AOwner: TObject);
    /// <inheritdoc/>
    function Owns(AOwner: TObject; const AFileName: string): Boolean;
    /// <inheritdoc/>
    function IsOwned(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function IsUsed(const AFileName, AKey: string; AOwnersOnly: Boolean): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

{ TIndexFileDefines }

function TIndexFileDefines.DefinesOf(const AFileName: string): TArray<string>;
begin
  // RTL, VCL und FMX einmal je Compiler und Plattform statt je Projekt-Defines (#647).
  if IsUnder(AFileName, LibraryRoots) then
  begin
    Result := LibraryDefines;
  end
  else
  begin
    Result := Project;
  end;
end;

function TIndexFileDefines.KeyOf(const AFileName: string): string;
begin
  Result := KeyFrom(DefinesOf(AFileName));
end;

class function TIndexFileDefines.KeyFrom(const ADefines: TArray<string>): string;
begin
  Result := AnsiUpperCase(String.Join(';', ADefines));
end;

class function TIndexFileDefines.IsUnder(const AFileName: string; const ARoots: TArray<string>): Boolean;
var
  mRoot: string;
begin
  // Windows-Pfade auch unter anderen Systemen (Tests): beide Trenner gelten.
  Result := False;
  for mRoot in ARoots do
  begin
    if (mRoot <> '') and AFileName.StartsWith(mRoot, True) and (CharInSet(mRoot[Length(mRoot)], ['\', '/']) or
      ((Length(AFileName) > Length(mRoot)) and CharInSet(AFileName[Length(mRoot) + 1], ['\', '/']))) then
    begin
      Exit(True);
    end;
  end;
end;

{ TIndexActiveProjects.TProject }

constructor TIndexActiveProjects.TProject.Create(const AFiles: TArray<string>; const ADefines: TIndexFileDefines);
var
  mFileName: string;
begin
  inherited Create;
  Files := TDictionary<string, Boolean>.Create(Length(AFiles));
  for mFileName in AFiles do
  begin
    Files.AddOrSetValue(TPathKeys.KeyOf(mFileName), True);
  end;
  ProjectKey := TIndexFileDefines.KeyFrom(ADefines.Project);
  LibraryKey := TIndexFileDefines.KeyFrom(ADefines.LibraryDefines);
  LibraryRoots := ADefines.LibraryRoots;
end;

destructor TIndexActiveProjects.TProject.Destroy;
begin
  Files.Free;
  inherited;
end;

function TIndexActiveProjects.TProject.KeyOf(const AFileName: string): string;
begin
  Result := ProjectKey;
  if TIndexFileDefines.IsUnder(AFileName, LibraryRoots) then
  begin
    Result := LibraryKey;
  end;
end;

{ TIndexActiveProjects }

constructor TIndexActiveProjects.Create;
begin
  inherited Create;
  FProjects := TObjectDictionary<TObject, TProject>.Create([doOwnsValues]);
  FLock := TObject.Create;
end;

destructor TIndexActiveProjects.Destroy;
begin
  FLock.Free;
  FProjects.Free;
  inherited;
end;

procedure TIndexActiveProjects.Announce(AOwner: TObject; const AFiles: TArray<string>;
  const ADefines: TIndexFileDefines);
var
  mProject: TProject;
begin
  // Die Dateitabelle außerhalb der Sperre füllen: Andere Aufbauten fragen je Unit an.
  mProject := TProject.Create(AFiles, ADefines);
  TMonitor.Enter(FLock);
  try
    FProjects.AddOrSetValue(AOwner, mProject);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TIndexActiveProjects.Withdraw(AOwner: TObject);
begin
  TMonitor.Enter(FLock);
  try
    FProjects.Remove(AOwner);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TIndexActiveProjects.Owns(AOwner: TObject; const AFileName: string): Boolean;
var
  mProject: TProject;
begin
  TMonitor.Enter(FLock);
  try
    Result := FProjects.TryGetValue(AOwner, mProject) and mProject.Files.ContainsKey(TPathKeys.KeyOf(AFileName));
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TIndexActiveProjects.IsOwned(const AFileName: string): Boolean;
var
  mProject: TProject;
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  Result := False;
  TMonitor.Enter(FLock);
  try
    for mProject in FProjects.Values do
    begin
      Result := Result or mProject.Files.ContainsKey(mKey);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TIndexActiveProjects.IsUsed(const AFileName, AKey: string; AOwnersOnly: Boolean): Boolean;
var
  mProject: TProject;
  mFileKey: string;
begin
  mFileKey := TPathKeys.KeyOf(AFileName);
  Result := False;
  TMonitor.Enter(FLock);
  try
    for mProject in FProjects.Values do
    begin
      if (mProject.KeyOf(AFileName) = AKey) and (not AOwnersOnly or mProject.Files.ContainsKey(mFileKey)) then
      begin
        Exit(True);
      end;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
