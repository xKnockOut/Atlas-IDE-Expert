/// <summary>Vertrag des Fensters „Projektoptionen“ zwischen Kern und IDE-Seite: Tabelle, Ebenen, Schreibvertrag und
/// Dienste.</summary>
/// <remarks>
/// Fenster „Projektoptionen“ (#525): Vertrag zwischen dem Kern (Atlas.IDE.Build.ProjectOptions.Providers.View liest die
/// Antwort und baut die Argumente, Providers.Editing bearbeitet, #3875) und der IDE-Seite (Hosting). Filtern und die
/// Texte der Zellen und Spalten rechnen die Records selbst. Die Tabelle kommt fertig vom Server
/// (atlas.server.projectOptions): eine Zeile je Option, eine Spalte je Konfiguration und Plattform; das Plugin liest
/// die Projektdateien nicht selbst.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Gruppe einer Option, in der Reihenfolge der Anzeige.</summary>
  TAtlasProjectOptionGroup = (Compiler, Linker, SearchPaths, Defines, Output, VersionInfo, Other);

  /// <summary>Art des Werts einer Option, bestimmt den Editor der Zelle.</summary>
  TAtlasOptionValueKind = (Text, YesNo, Choice, List, Path);

  /// <summary>Aktion auf einer Zelle: bearbeiten, auf die Basis verschieben, in alle Spalten übernehmen, auf den
  /// geerbten Wert zurücksetzen, Wert aus dem anderen Projekt übernehmen.</summary>
  TAtlasProjectOptionAction = (Edit, MoveToBase, CopyToAll, ResetToInherited, TakeFromOther);
  {$SCOPEDENUMS OFF}

  /// <summary>Ebene, auf der eine Option gesetzt wird (#3875): Basis des Projekts oder Konfiguration, wahlweise mit
  /// Plattform.</summary>
  TAtlasProjectOptionSite = record
    Project: string;
    IsBase: Boolean;
    Config: string;
    Platform: string;
  end;

  TAtlasProjectOptionColumn = record
    /// <summary>Pfad der Projektdatei; mit zwei Projekten im Vergleich unterscheidet er die Spalten.</summary>
    Project: string;
    Config: string;
    Platform: string;
    /// <summary>„Debug · Win32“, „Basis“.</summary>
    Caption: string;
    IsBase: Boolean;
    /// <summary>Ebene, für die die Spalte steht.</summary>
    function Site: TAtlasProjectOptionSite;
  end;

  TAtlasProjectOptionCell = record
    /// <summary>Die Option kommt in dieser Spalte vor; sonst ist die Zelle leer.</summary>
    Present: Boolean;
    /// <summary>Wirksamer Wert; bei Listen die Einträge durch ';' getrennt.</summary>
    Value: string;
    /// <summary>Wo der Wert gesetzt wird („Projekt“, „Konfiguration Release, Plattform Win64“).</summary>
    Origin: string;
    /// <summary>Weicht von mindestens einer anderen Spalte der Zeile ab.</summary>
    Differs: Boolean;
    /// <summary>Bei Listen: Einträge, die in keiner anderen Spalte stehen.</summary>
    OnlyHere: TArray<string>;
    /// <summary>Im Fenster geändert und noch nicht gespeichert (#3875); Value ist dann der Wert aus der IDE.</summary>
    Pending: Boolean;
    /// <summary>Text der Zelle für die Liste: leer ohne Wert; Einträge einer Liste mit „; “.</summary>
    function Text: string;
    /// <summary>Einträge, die nur diese Zelle hat, mit „; “; '' ohne.</summary>
    function OnlyHereText: string;
  end;

  TAtlasProjectOptionRow = record
    Name: string;
    Group: TAtlasProjectOptionGroup;
    IsList: Boolean;
    Differs: Boolean;
    /// <summary>Eine Zelle je Spalte, in der Reihenfolge von Columns.</summary>
    Cells: TArray<TAtlasProjectOptionCell>;
  end;

  TAtlasProjectOptionRows = TArray<TAtlasProjectOptionRow>;

  TAtlasProjectOptionsView = record
    Columns: TArray<TAtlasProjectOptionColumn>;
    Rows: TAtlasProjectOptionRows;
    /// <summary>Die Zeilen, die zwischen den Spalten abweichen.</summary>
    function Deviations: TAtlasProjectOptionRows;
    /// <summary>Zeilen für die Anzeige: mit AOnlyDeviations nur abweichende, mit AQuery nur solche, deren Name oder
    /// Wert den Suchtext enthält (ohne Beachtung der Groß- und Kleinschreibung).</summary>
    function Select(AOnlyDeviations: Boolean; const AQuery: string): TAtlasProjectOptionRows;
    /// <summary>Anzahl der Projekte in den Spalten.</summary>
    function ProjectCount: Integer;
    /// <summary>Kopf der Spalte AIndex; mit mehreren Projekten „Projekt: Debug · Win32“.</summary>
    function ColumnCaption(AIndex: Integer): string;
    /// <summary>Name des Projekts ohne Ordner und Endung.</summary>
    class function ProjectName(const AProject: string): string; static;
  end;

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasProjectOptionsRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Projektdateien der Gruppe, das aktive Projekt zuerst; leer ohne Projekt.</summary>
  TAtlasProjectOptionsProjects = reference to function: TArray<string>;

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasProjectOptionsLogic = interface
    ['{2F47D119-A576-422C-B77B-1F55947CE251}']
    /// <summary>Antwort des Servers lesen; False bei leerer oder unlesbarer Antwort.</summary>
    function Read(const AText: string; out AView: TAtlasProjectOptionsView): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array: die Projekte und, ob je Projekt die Spalte „Basis“ dazukommt.
    /// </summary>
    function Arguments(const AProjects: TArray<string>; AWithBase: Boolean): string;
  end;

  /// <summary>Eigener Wert der Option auf der Ebene; False = dort nicht eigen gesetzt.</summary>
  TAtlasOptionOwnValue = reference to function(const ASite: TAtlasProjectOptionSite; const AOption: string;
    out AValue: string): Boolean;
  /// <summary>Wirksamer Wert mit Vererbung (Plattform › Konfiguration › Basis-Plattform › Basis). True, sobald die
  /// Option auf der Ebene oder einer Elternebene gesetzt ist, auch auf ''. False, wenn sie in der ganzen Kette
  /// nirgends gesetzt ist oder die Ebene fehlt; AValue ist dann ''. Ob es die Ebene gibt, beantwortet nur
  /// HasSite.</summary>
  TAtlasOptionEffective = reference to function(const ASite: TAtlasProjectOptionSite; const AOption: string;
    out AValue: string): Boolean;
  /// <summary>Wert auf der Ebene setzen.</summary>
  TAtlasOptionWrite = reference to function(const ASite: TAtlasProjectOptionSite;
    const AOption, AValue: string): Boolean;
  /// <summary>Eigenen Wert auf der Ebene entfernen; danach gilt der geerbte.</summary>
  TAtlasOptionRemove = reference to function(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
  /// <summary>Projekt speichern.</summary>
  TAtlasOptionSave = reference to function(const AProject: string): Boolean;
  /// <summary>Gibt es die Ebene im Projekt?</summary>
  TAtlasOptionHasSite = reference to function(const ASite: TAtlasProjectOptionSite): Boolean;

  /// <summary>Schreibvertrag für Projektoptionen (#3875); die Shell füllt ihn über die Open Tools API.</summary>
  TAtlasProjectOptionsStore = record
    HasSite: TAtlasOptionHasSite;
    OwnValue: TAtlasOptionOwnValue;
    Effective: TAtlasOptionEffective;
    Write: TAtlasOptionWrite;
    Remove: TAtlasOptionRemove;
    Save: TAtlasOptionSave;
    /// <summary>Alle Methodenreferenzen gesetzt.</summary>
    function Assigned: Boolean;
  end;

  /// <summary>Bearbeitungssitzung des Fensters: schreibt über den Vertrag und merkt sich, was ungespeichert ist. Nur im
  /// Hauptthread.</summary>
  IAtlasProjectOptionsSession = interface
    ['{7D5E21B8-3A94-4C6F-B07D-E12F8A4C9D53}']
    /// <summary>Vertrag gesetzt und Ebene im Projekt vorhanden?</summary>
    function HasSite(const ASite: TAtlasProjectOptionSite): Boolean;
    /// <summary>Ist die Option auf genau dieser Ebene eigen gesetzt (auch auf '')?</summary>
    function IsOwn(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
    /// <summary>Wert genau auf der Ebene setzen; False ohne Ebene oder wenn das Schreiben scheitert.</summary>
    function SetValue(const ASite: TAtlasProjectOptionSite; const AOption, AValue: string): Boolean;
    /// <summary>Eigenen Wert der Ebene entfernen; danach gilt der geerbte.</summary>
    function ResetValue(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
    /// <summary>Antwort des Servers mit den Werten aus der IDE für alle ungespeicherten Zellen.</summary>
    function Overlay(const AView: TAtlasProjectOptionsView): TAtlasProjectOptionsView;
    /// <summary>Gibt es ungespeicherte Änderungen?</summary>
    function HasPending: Boolean;
    /// <summary>Projekte mit ungespeicherten Änderungen, ohne Doppelte.</summary>
    function PendingProjects: TArray<string>;
    /// <summary>Jedes geänderte Projekt einmal speichern; Einträge gespeicherter Projekte kommen aus dem Journal.
    /// </summary>
    function Save: Boolean;
    /// <summary>Journal rückwärts: Originalwert zurückschreiben bzw. neuen eigenen Wert entfernen; nur erfolgreich
    /// zurückgeschriebene Einträge kommen aus dem Journal.</summary>
    function Discard: Boolean;
  end;

  /// <summary>Bearbeiten der Zellen (#3875): Sitzungen, Werteart, Prüfung und Aktionen; umgesetzt in
  /// Atlas.IDE.Build.ProjectOptions.Providers.Editing.</summary>
  IAtlasProjectOptionsEditing = interface
    ['{E08B4F16-92CD-4A37-85F1-6C3D70BE29A4}']
    /// <summary>Neue Sitzung über den Schreibvertrag AStore, ohne ungespeicherte Änderungen.</summary>
    function NewSession(const AStore: TAtlasProjectOptionsStore): IAtlasProjectOptionsSession;
    /// <summary>Werteart der Option nach Name, Liste und dem Beispielwert ASample.</summary>
    function KindOf(const AName: string; AIsList: Boolean; const ASample: string): TAtlasOptionValueKind;
    /// <summary>Erlaubte Werte einer bekannten Aufzählung; leer, wenn die Option keine ist.</summary>
    function Choices(const AName: string): TArray<string>;
    /// <summary>Eingabe AText in der Form, in der sie gespeichert wird.</summary>
    function Normalize(AKind: TAtlasOptionValueKind; const AText, AName: string): string;
    /// <summary>Eingabe prüfen; leer ist immer gültig. Bei Fehler enthält AAllowed die erlaubten Werte, durch „; “
    /// getrennt.</summary>
    function Validate(AKind: TAtlasOptionValueKind; const AName, AText: string; out AAllowed: string): Boolean;
    /// <summary>Angebotene Aktionen der Zelle; ohne Sitzung (ASession nil) nie „Zurücksetzen“.</summary>
    function Available(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer;
      const ASession: IAtlasProjectOptionsSession): TArray<TAtlasProjectOptionAction>;
    /// <summary>True, wenn AAction unter AActions steht.</summary>
    function Offers(const AActions: TArray<TAtlasProjectOptionAction>; AAction: TAtlasProjectOptionAction): Boolean;
    /// <summary>Aktion ausführen; AValue nur für Edit (bereits normalisiert). False, wenn sie nicht angeboten ist oder
    /// ein Schreibschritt scheitert.</summary>
    function Apply(const ASession: IAtlasProjectOptionsSession; const AView: TAtlasProjectOptionsView;
      ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction; const AValue: string): Boolean;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasProjectOptionsServices = record
    Logic: IAtlasProjectOptionsLogic;
    Run: TAtlasProjectOptionsRun;
    Projects: TAtlasProjectOptionsProjects;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Schreibvertrag; nicht gesetzt = Bearbeiten aus.</summary>
    Store: TAtlasProjectOptionsStore;
    /// <summary>Bearbeiten der Zellen; nil = Bearbeiten aus.</summary>
    Editing: IAtlasProjectOptionsEditing;
  end;

implementation

const
  /// <summary>Trenner der Einträge einer Liste in der Anzeige.</summary>
  cListSeparator = '; ';

{ TAtlasProjectOptionColumn }

function TAtlasProjectOptionColumn.Site: TAtlasProjectOptionSite;
begin
  Result := Default(TAtlasProjectOptionSite);
  Result.Project := Project;
  Result.IsBase := IsBase;
  if not IsBase then
  begin
    Result.Config := Config;
    Result.Platform := Platform;
  end;
end;

{ TAtlasProjectOptionCell }

function TAtlasProjectOptionCell.Text: string;
begin
  Result := '';
  if Present then
  begin
    Result := Value.Replace(';', cListSeparator);
  end;
end;

function TAtlasProjectOptionCell.OnlyHereText: string;
begin
  Result := string.Join(cListSeparator, OnlyHere);
end;

{ TAtlasProjectOptionsStore }

function TAtlasProjectOptionsStore.Assigned: Boolean;
begin
  Result := System.Assigned(HasSite) and System.Assigned(OwnValue) and System.Assigned(Effective)
    and System.Assigned(Write) and System.Assigned(Remove) and System.Assigned(Save);
end;

{ TAtlasProjectOptionsView }

function TAtlasProjectOptionsView.Deviations: TAtlasProjectOptionRows;
var
  mRow: TAtlasProjectOptionRow;
begin
  Result := nil;
  for mRow in Rows do
  begin
    if mRow.Differs then
    begin
      Result := Result + [mRow];
    end;
  end;
end;

/// <summary>Enthält die Zeile den Suchtext in Namen oder einem Wert?</summary>
function RowMatches(const ARow: TAtlasProjectOptionRow; const AQuery: string): Boolean;
var
  mCell: TAtlasProjectOptionCell;
begin
  Result := ARow.Name.ToLower.Contains(AQuery.ToLower);
  for mCell in ARow.Cells do
  begin
    if mCell.Present and mCell.Value.ToLower.Contains(AQuery.ToLower) then
    begin
      Result := True;
    end;
  end;
end;

function TAtlasProjectOptionsView.Select(AOnlyDeviations: Boolean; const AQuery: string): TAtlasProjectOptionRows;
var
  mRow: TAtlasProjectOptionRow;
  mQuery: string;
begin
  Result := nil;
  mQuery := AQuery.Trim;
  for mRow in Rows do
  begin
    if (not AOnlyDeviations or mRow.Differs) and ((mQuery = '') or RowMatches(mRow, mQuery)) then
    begin
      Result := Result + [mRow];
    end;
  end;
end;

function TAtlasProjectOptionsView.ProjectCount: Integer;
var
  mColumn: TAtlasProjectOptionColumn;
  mSeen: TArray<string>;
  mProject: string;
  mKnown: Boolean;
begin
  mSeen := nil;
  for mColumn in Columns do
  begin
    mKnown := False;
    for mProject in mSeen do
    begin
      if mProject = mColumn.Project then
      begin
        mKnown := True;
      end;
    end;
    if not mKnown then
    begin
      mSeen := mSeen + [mColumn.Project];
    end;
  end;
  Result := Length(mSeen);
end;

function TAtlasProjectOptionsView.ColumnCaption(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex < 0) or (AIndex >= Length(Columns)) then
  begin
    Exit;
  end;
  Result := Columns[AIndex].Caption;
  if ProjectCount > 1 then
  begin
    Result := ProjectName(Columns[AIndex].Project) + ': ' + Result;
  end;
end;

class function TAtlasProjectOptionsView.ProjectName(const AProject: string): string;
var
  mName: string;
  mDot: Integer;
begin
  mName := AProject.Replace('\', '/');
  Result := mName.Substring(mName.LastIndexOf('/') + 1);
  mDot := Result.LastIndexOf('.');
  if mDot > 0 then
  begin
    Result := Result.Substring(0, mDot);
  end;
end;

end.
