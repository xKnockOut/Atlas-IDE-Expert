/// <summary>Vertrag der Zuordnung von Delphi-Projekten zu Tracker-Projekten: Zeile und Kontext.</summary>
/// <remarks>
/// Zuordnung (#1261), ohne VCL und Open Tools API: „Gilt für“, Verbindung und Tracker-Projekt mit den Arbeitskopien
/// (#1926), dazu was die Seite Issue-Tracker vom aktiven Projekt weiß.
/// Auflösen, Lesen und Schreiben liegen im Feature.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Projects;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

type
  /// <summary>Zeile der Tabelle Projekte: „Gilt für“, Verbindung und Tracker-Projekt.</summary>
  TAtlasTrackerProjectMapping = record
    /// <summary>Pfad einer .dproj, einer .groupproj oder eines Ordners, wie eingegeben.</summary>
    Match: string;
    /// <summary>Name der Verbindung aus issues.connections.</summary>
    Connection: string;
    /// <summary>YouTrack-Projekt-ID ("KASSE"), GitHub "owner/repo".</summary>
    Project: string;
    /// <summary>Arbeitskopien (#1926), wie eingegeben; die erste ist die Haupt-Arbeitskopie. Leer = Ordner aus
    /// „Gilt für“.</summary>
    Paths: TArray<string>;
    /// <summary>Gruppe, für die neue Kommentare geschrieben werden, wenn nichts gewählt ist (#2436, YouTrack); '' =
    /// für alle.</summary>
    CommentVisibility: string;
    /// <summary>Versionsfeld des Tracker-Projekts (YouTrack, „Fix versions“); '' = automatisch.</summary>
    VersionField: string;
    Source: TAtlasTrackerConnectionSource;
    /// <summary>Zuordnung ohne Leerraum am Rand.</summary>
    class function Create(const AMatch, AConnection, AProject: string): TAtlasTrackerProjectMapping; static;
    /// <summary>Zeile aus dem Abschnitt tracker der .atlas des Projekts AProjectFile (schreibgeschützt).</summary>
    class function FromTeamFile(const AProjectFile, AConnection, AProject: string): TAtlasTrackerProjectMapping;
      static;
    /// <summary>APath getrimmt und ohne Trenner am Ende (außer bei „C:\“ und „\\“).</summary>
    class function WithoutTrailingDelimiter(const APath: string): string; static;
    /// <summary>Stammt die Zuordnung aus der Teamdatei (nicht änderbar)?</summary>
    function ReadOnly: Boolean;
    /// <summary>Ordner aus „Gilt für“: bei .dproj und .groupproj deren Ordner, sonst der Pfad selbst (wie
    /// eingegeben, ohne „\“ am Ende).</summary>
    function MatchFolder: string;
    /// <summary>Haupt-Arbeitskopie: erster Eintrag aus Paths, sonst MatchFolder.</summary>
    function MainFolder: string;
    /// <summary>Alle Arbeitskopien: Paths, sonst nur MatchFolder.</summary>
    function Folders: TArray<string>;
  end;

  /// <summary>Was die Seite Issue-Tracker zur Tabelle Projekte braucht: aktives Projekt, geöffnete .groupproj
  /// (wenn das Projekt darin ist) und die Zeile aus dessen .atlas.</summary>
  TAtlasTrackerProjectContext = record
    ProjectFile: string;
    GroupFile: string;
    /// <summary>Zeilen aus der .atlas (schreibgeschützt); leer ohne tracker.</summary>
    Team: TArray<TAtlasTrackerProjectMapping>;
    /// <summary>Leerer Kontext ohne Teamdatei.</summary>
    class function Empty: TAtlasTrackerProjectContext; static;
    /// <summary>Gibt es Zuordnungen aus der Teamdatei?</summary>
    function HasTeam: Boolean;
  end;

implementation

const
  cProjectExt = '.dproj';
  cGroupExt = '.groupproj';
  // Länge der kürzesten Wurzel mit Trenner („C:\“).
  cRootLength = 3;

/// <summary>Ordner von AFile; Trenner „\“ und „/“ (ExtractFileDir kennt unter Linux nur „/“).</summary>
function FolderOfFile(const AFile: string): string;
begin
  Result := TAtlasTrackerProjectMapping.WithoutTrailingDelimiter(Copy(AFile, 1, LastDelimiter('\/', AFile) - 1));
end;

/// <summary>Nennt AMatch eine .dproj oder .groupproj statt eines Ordners?</summary>
function NamesFile(const AMatch: string): Boolean;
var
  mExt: string;
begin
  mExt := ExtractFileExt(TAtlasTrackerProjectMapping.WithoutTrailingDelimiter(AMatch));
  Result := SameText(mExt, cProjectExt) or SameText(mExt, cGroupExt);
end;

{ TAtlasTrackerProjectMapping }

class function TAtlasTrackerProjectMapping.Create(const AMatch, AConnection,
  AProject: string): TAtlasTrackerProjectMapping;
begin
  Result.Match := Trim(AMatch);
  Result.Connection := Trim(AConnection);
  Result.Project := Trim(AProject);
  Result.Paths := nil;
  Result.CommentVisibility := '';
  Result.VersionField := '';
  Result.Source := TAtlasTrackerConnectionSource.Personal;
end;

class function TAtlasTrackerProjectMapping.FromTeamFile(const AProjectFile, AConnection,
  AProject: string): TAtlasTrackerProjectMapping;
begin
  Result := Create(AProjectFile, AConnection, AProject);
  Result.Source := TAtlasTrackerConnectionSource.TeamFile;
end;

class function TAtlasTrackerProjectMapping.WithoutTrailingDelimiter(const APath: string): string;
begin
  Result := Trim(APath);
  while (Length(Result) > cRootLength) and CharInSet(Result[Length(Result)], ['\', '/']) do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

function TAtlasTrackerProjectMapping.ReadOnly: Boolean;
begin
  Result := Source = TAtlasTrackerConnectionSource.TeamFile;
end;

function TAtlasTrackerProjectMapping.MatchFolder: string;
begin
  if NamesFile(Match) then
  begin
    Result := FolderOfFile(Match);
  end
  else
  begin
    Result := WithoutTrailingDelimiter(Match);
  end;
end;

function TAtlasTrackerProjectMapping.MainFolder: string;
begin
  if Length(Paths) > 0 then
  begin
    Result := WithoutTrailingDelimiter(Paths[0]);
  end
  else
  begin
    Result := MatchFolder;
  end;
end;

function TAtlasTrackerProjectMapping.Folders: TArray<string>;
var
  mIndex: Integer;
begin
  if Length(Paths) = 0 then
  begin
    Result := [MatchFolder];
    Exit;
  end;
  SetLength(Result, Length(Paths));
  for mIndex := 0 to High(Paths) do
  begin
    Result[mIndex] := WithoutTrailingDelimiter(Paths[mIndex]);
  end;
end;

{ TAtlasTrackerProjectContext }

class function TAtlasTrackerProjectContext.Empty: TAtlasTrackerProjectContext;
begin
  Result := Default(TAtlasTrackerProjectContext);
  Result.Team := nil;
end;

function TAtlasTrackerProjectContext.HasTeam: Boolean;
begin
  Result := Length(Team) > 0;
end;

end.
