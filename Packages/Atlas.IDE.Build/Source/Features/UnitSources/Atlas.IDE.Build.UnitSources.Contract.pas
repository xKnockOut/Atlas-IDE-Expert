/// <summary>Suchpfad-Doktor: Vertrag zwischen Kern und IDE-Seite, Zeilen des Fensters und Beschreibung von
/// Dateien.</summary>
/// <remarks>
/// Suchpfad-Doktor (#2624): Vertrag zwischen dem Kern (Atlas.IDE.Build.UnitSources.Providers.View: Antwort lesen,
/// Suchpfad umbauen) und der IDE-Seite (Hosting); dazu die Zeilen des Fensters (je Fundort eine, die erste einer Unit
/// gewinnt) und die Beschreibung von Dateien („2026-10-02 09:12 · 12 KB“). Den Bericht liefert der Server
/// (atlas.server.unitSources): je Unit des Projekts alle Fundorte in der Reihenfolge des Compilers mit Datum und Größe
/// von .pas und .dcu und die Auffälligkeiten; das Plugin kennt weder die Unit-Suche noch die Projektdateien. </remarks>
unit Atlas.IDE.Build.UnitSources.Contract;

interface

uses
  System.SysUtils;

const
  /// <summary>Größe einer Datei, die der Bericht nicht nennt.</summary>
  cNoFileSize = -1;

type
  /// <summary>Wo im Suchweg des Compilers ein Fund liegt (wie im Bericht des Servers).</summary>
  TAtlasUnitHitOrigin = (ProjectFile, ProjectFolder, SearchPath, DcuOutput, Library_);

  /// <summary>Was an einer Unit auffällt.</summary>
  TAtlasUnitIssue = (Multiple, CompiledWithoutSource, CompiledOlder);
  TAtlasUnitIssues = set of TAtlasUnitIssue;

  /// <summary>Eine Datei (.pas oder .dcu) an einem Fundort; Exists = False: es gibt sie dort nicht.</summary>
  TAtlasUnitFile = record
    Exists: Boolean;
    FileName: string;
    /// <summary>Änderungszeit in UTC wie der Server sie nennt (ISO 8601); '' ohne Angabe.</summary>
    Stamp: string;
    /// <summary>Größe in Bytes; -1 ohne Angabe.</summary>
    Size: Int64;
  end;

  /// <summary>Ein Fundort einer Unit.</summary>
  TAtlasUnitHit = record
    Origin: TAtlasUnitHitOrigin;
    Folder: string;
    UnitName: string;
    Source: TAtlasUnitFile;
    Compiled: TAtlasUnitFile;
  end;

  TAtlasUnitEntry = record
    UnitName: string;
    Issues: TAtlasUnitIssues;
    /// <summary>Alle Fundorte in der Reihenfolge des Compilers; der erste gewinnt.</summary>
    Hits: TArray<TAtlasUnitHit>;
  end;

  TAtlasUnitSourcesReport = record
    Project: string;
    Config: string;
    Platform: string;
    /// <summary>Wie viele Units untersucht wurden.</summary>
    Examined: Integer;
    /// <summary>Wie viele davon auffallen.</summary>
    IssueCount: Integer;
    /// <summary>Ein Ordner mit offenem Makro blieb ungelesen: Der Bericht ist unsicher.</summary>
    Uncertain: Boolean;
    OpenFolders: TArray<string>;
    Entries: TArray<TAtlasUnitEntry>;
  end;

  /// <summary>Eine Zeile des Fensters: ein Fundort einer Unit.</summary>
  TAtlasUnitRow = record
    EntryIndex: Integer;
    /// <summary>Index in Hits der Unit; -1: die Unit liegt nirgends auf den Pfaden.</summary>
    HitIndex: Integer;
    /// <summary>Erster Fundort der Unit: er gewinnt.</summary>
    Winner: Boolean;
    /// <summary>Erste Zeile der Unit: zeigt den Namen und die Auffälligkeiten.</summary>
    First: Boolean;
    /// <summary>Der Fund gewinnt gegen andere Fundorte derselben Unit; nur dann hebt die Liste ihn hervor (fett).
    /// </summary>
    StandsOut: Boolean;
  end;

  TAtlasUnitSourcesRows = record
  public
    /// <summary>Zeilen des Berichts in der Reihenfolge der Einträge.</summary>
    class function Build(const AReport: TAtlasUnitSourcesReport): TArray<TAtlasUnitRow>; static;
    /// <summary>Fundort der Zeile; Default (leerer Ordner), wenn die Unit nirgends liegt.</summary>
    class function HitOf(const AReport: TAtlasUnitSourcesReport; const ARow: TAtlasUnitRow): TAtlasUnitHit; static;
    /// <summary>Datei, Änderungszeit (UTC) und Größe als Text; '' ohne die Datei, „–“ ohne Angaben.</summary>
    class function Describe(const AFile: TAtlasUnitFile): string; static;
    /// <summary>Größe als „123 B“ oder „12 KB“; '' bei unbekannter Größe.</summary>
    class function SizeText(ASize: Int64): string; static;
    /// <summary>Änderungszeit als „2026-10-02 09:12“; '' bei leerer Angabe.</summary>
    class function StampText(const AStamp: string): string; static;
    /// <summary>Kann der Ordner des Fundorts aus dem Suchpfad genommen oder darin verschoben werden? Nur Fundorte, die
    /// über den Suchpfad des Projekts kommen.</summary>
    class function CanChangePath(const AHit: TAtlasUnitHit): Boolean; static;
    /// <summary>Gibt es eine .dcu am Fundort, die gelöscht werden könnte?</summary>
    class function CanDeleteCompiled(const AHit: TAtlasUnitHit): Boolean; static;
  end;

  /// <summary>Was mit einem Ordner im Suchpfad des Projekts geschehen soll.</summary>
  TAtlasSearchPathAction = (Remove, MoveFirst, MoveLast);

  /// <summary>Ausgang einer Änderung am Suchpfad.</summary>
  TAtlasSearchPathOutcome = (Done, NotInPath, Failed);

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasUnitSourcesRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Projektdatei des Berichts (das aktive Projekt); '' ohne Projekt.</summary>
  TAtlasUnitSourcesProject = reference to function: string;

  /// <summary>Ordner im Explorer öffnen.</summary>
  TAtlasUnitSourcesOpenFolder = reference to procedure(const AFolder: string);

  /// <summary>Ordner im Suchpfad des aktiven Projekts nehmen oder verschieben: über die Projektoptionen der IDE, in
  /// jeder Ebene (Basis und Konfigurationen), in der er steht; die IDE kann es rückgängig machen.</summary>
  TAtlasUnitSourcesChangePath = reference to function(const AProject, AFolder: string;
    AAction: TAtlasSearchPathAction): TAtlasSearchPathOutcome;

  /// <summary>Datei löschen (nach der Rückfrage des Dialogs); False, wenn sie bleibt.</summary>
  TAtlasUnitSourcesDeleteFile = reference to function(const AFileName: string): Boolean;

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasUnitSourcesLogic = interface
    ['{26B84395-4256-46AF-A615-5148706DE217}']
    /// <summary>Antwort des Servers lesen; False bei leerer oder unlesbarer Antwort.</summary>
    function Read(const AText: string; out AReport: TAtlasUnitSourcesReport): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array: das Projekt und all.</summary>
    function Arguments(const AProject: string; AAll: Boolean): string;
    /// <summary>Baut die Einträge einer Ebene um: AResolved[i] ist AEntries[i] mit eingesetzten Makros. False, wenn
    /// AFolder in keinem Eintrag steht oder die Liste schon so aussieht (Abgleich vorn bzw. hinten); ANew bleibt dann
    /// gleich AEntries.</summary>
    function ApplyPath(const AEntries, AResolved: TArray<string>; const AFolder: string;
      AAction: TAtlasSearchPathAction; out ANew: TArray<string>): Boolean;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasUnitSourcesServices = record
    Logic: IAtlasUnitSourcesLogic;
    Run: TAtlasUnitSourcesRun;
    Project: TAtlasUnitSourcesProject;
    OpenFolder: TAtlasUnitSourcesOpenFolder;
    ChangePath: TAtlasUnitSourcesChangePath;
    DeleteFile: TAtlasUnitSourcesDeleteFile;
    /// <summary>Rückfrage mit Ja und Nein (Tests, Einbettung); nil: die Meldung der VCL.</summary>
    Confirm: TFunc<string, Boolean>;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

uses
  System.Math;

const
  cNoFacts = '–';
  cSeparator = ' · ';
  cKilo = 1024;
  /// <summary>Länge von „2026-10-02T09:12“ in der ISO-Zeit des Servers.</summary>
  cStampLength = 16;
  cTimeMarkerPos = 11;
  

{ TAtlasUnitSourcesRows }

class function TAtlasUnitSourcesRows.Build(const AReport: TAtlasUnitSourcesReport): TArray<TAtlasUnitRow>;
var
  mCount, mEntry, mHit, mAt: Integer;
begin
  mCount := 0;
  for mEntry := 0 to High(AReport.Entries) do
  begin
    Inc(mCount, Length(AReport.Entries[mEntry].Hits));
    if Length(AReport.Entries[mEntry].Hits) = 0 then
    begin
      Inc(mCount);
    end;
  end;
  Result := nil;
  SetLength(Result, mCount);
  mAt := 0;
  for mEntry := 0 to High(AReport.Entries) do
  begin
    for mHit := 0 to Max(High(AReport.Entries[mEntry].Hits), 0) do
    begin
      Result[mAt].EntryIndex := mEntry;
      Result[mAt].HitIndex := mHit;
      if Length(AReport.Entries[mEntry].Hits) = 0 then
      begin
        Result[mAt].HitIndex := -1;
      end;
      Result[mAt].Winner := mHit = 0;
      Result[mAt].First := mHit = 0;
      Result[mAt].StandsOut := (mHit = 0) and (Length(AReport.Entries[mEntry].Hits) > 1);
      Inc(mAt);
    end;
  end;
end;

class function TAtlasUnitSourcesRows.HitOf(const AReport: TAtlasUnitSourcesReport;
  const ARow: TAtlasUnitRow): TAtlasUnitHit;
begin
  Result := Default(TAtlasUnitHit);
  if (ARow.EntryIndex >= 0) and (ARow.EntryIndex <= High(AReport.Entries)) and (ARow.HitIndex >= 0) and
    (ARow.HitIndex <= High(AReport.Entries[ARow.EntryIndex].Hits)) then
  begin
    Result := AReport.Entries[ARow.EntryIndex].Hits[ARow.HitIndex];
  end;
end;

class function TAtlasUnitSourcesRows.SizeText(ASize: Int64): string;
begin
  Result := '';
  if ASize < 0 then
  begin
    Exit;
  end;
  if ASize < cKilo then
  begin
    Result := IntToStr(ASize) + ' B';
  end
  else
  begin
    Result := IntToStr(ASize div cKilo) + ' KB';
  end;
end;

class function TAtlasUnitSourcesRows.StampText(const AStamp: string): string;
begin
  Result := Copy(AStamp, 1, cStampLength);
  if (Length(Result) >= cTimeMarkerPos) and (Result[cTimeMarkerPos] = 'T') then
  begin
    Result[cTimeMarkerPos] := ' ';
  end;
end;

class function TAtlasUnitSourcesRows.Describe(const AFile: TAtlasUnitFile): string;
var
  mStamp, mSize: string;
begin
  Result := '';
  if not AFile.Exists then
  begin
    Exit;
  end;
  mStamp := StampText(AFile.Stamp);
  mSize := SizeText(AFile.Size);
  Result := mStamp;
  if (Result <> '') and (mSize <> '') then
  begin
    Result := Result + cSeparator;
  end;
  Result := Result + mSize;
  if Result = '' then
  begin
    Result := cNoFacts;
  end;
end;

class function TAtlasUnitSourcesRows.CanChangePath(const AHit: TAtlasUnitHit): Boolean;
begin
  Result := (AHit.Origin = TAtlasUnitHitOrigin.SearchPath) and (AHit.Folder <> '');
end;

class function TAtlasUnitSourcesRows.CanDeleteCompiled(const AHit: TAtlasUnitHit): Boolean;
begin
  Result := AHit.Compiled.Exists and (AHit.Compiled.FileName <> '');
end;

end.
