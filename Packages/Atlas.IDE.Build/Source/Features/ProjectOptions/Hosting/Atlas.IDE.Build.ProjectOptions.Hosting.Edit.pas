/// <summary>Bearbeiten der Projektoptionen ohne Open Tools API und VCL: Ebene einer Spalte, Schreiben, Journal zum
/// Verwerfen und Überlagerung der Serverantwort.</summary>
/// <remarks>
/// Projektoptionen bearbeiten (#3875), Kern ohne Open Tools API und ohne VCL: Ebene einer Spalte, Schreiben über
/// den Schreibvertrag, Journal der Originalwerte (Verwerfen) und Überlagerung der Serverantwort. Der Server liest
/// die .dproj von der Platte und liefert bis zum Speichern den alten Stand; darum legt die Sitzung über jede
/// Antwort die Werte, die sie über den Vertrag aus der IDE zurückliest.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Edit;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.ProjectOptions.Contract;

type
  /// <summary>Eintrag des Journals: Zustand einer Option auf einer Ebene vor dem ersten Schreiben.</summary>
  TAtlasProjectOptionJournalEntry = record
    Site: TAtlasProjectOptionSite;
    Option: string;
    HadOwn: Boolean;
    Original: string;
  end;

  /// <summary>Bearbeitungssitzung des Fensters: schreibt über den Vertrag und merkt sich, was ungespeichert ist.
  /// </summary>
  TAtlasProjectOptionsSession = class
  strict private
    FStore: TAtlasProjectOptionsStore;
    FJournal: TList<TAtlasProjectOptionJournalEntry>;
    /// <summary>Ist ASite eine Ebene, die die IDE kennt und die sich schreiben lässt?</summary>
    function IsSite(const ASite: TAtlasProjectOptionSite): Boolean;
    /// <summary>Index des Journaleintrags zu Ebene ASite und Option AOption; -1, wenn es keinen gibt.</summary>
    function IndexOf(const ASite: TAtlasProjectOptionSite; const AOption: string): Integer;
    /// <summary>Originalzustand merken; True, wenn der Eintrag in diesem Aufruf neu angelegt wurde.</summary>
    function Remember(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
    procedure Forget(ANew: Boolean);
    /// <summary>Streicht die Journaleinträge des Projekts AProject.</summary>
    procedure DropProject(const AProject: string);
    /// <summary>Index der Zeile der Option AOption in AView; -1, wenn es sie nicht gibt.</summary>
    function FindRow(const AView: TAtlasProjectOptionsView; const AOption: string): Integer;
    /// <summary>Spalte gehört zum Projekt des Eintrags und hat eine Ebene in der IDE.</summary>
    function OverlaysColumn(const ASite: TAtlasProjectOptionSite;
      const AEntry: TAtlasProjectOptionJournalEntry): Boolean;
    /// <summary>Eine Zelle mit dem Wert aus der IDE belegen; legt die Zeile bei Bedarf an (ARow).</summary>
    procedure OverlayCell(var AView: TAtlasProjectOptionsView; var ARow: Integer; AColumn: Integer;
      const AEntry: TAtlasProjectOptionJournalEntry);
    /// <summary>Legt den Wert des Journaleintrags AEntry über die betroffenen Zellen von AView und bestimmt die
    /// Abweichung der Zeile neu.</summary>
    procedure OverlayEntry(var AView: TAtlasProjectOptionsView; const AEntry: TAtlasProjectOptionJournalEntry);
  public
    /// <summary>Merkt den Schreibvertrag AStore und legt das leere Journal an.</summary>
    constructor Create(const AStore: TAtlasProjectOptionsStore);
    destructor Destroy; override;
    /// <summary>Ebene, für die die Spalte steht.</summary>
    class function SiteOf(const AColumn: TAtlasProjectOptionColumn): TAtlasProjectOptionSite; static;
    /// <summary>Gleiche Ebene (Projekt ohne Beachtung der Groß- und Kleinschreibung)?</summary>
    class function SameSite(const A, B: TAtlasProjectOptionSite): Boolean; static;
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

implementation

{ TAtlasProjectOptionsSession }

constructor TAtlasProjectOptionsSession.Create(const AStore: TAtlasProjectOptionsStore);
begin
  inherited Create;
  FStore := AStore;
  FJournal := TList<TAtlasProjectOptionJournalEntry>.Create;
end;

destructor TAtlasProjectOptionsSession.Destroy;
begin
  FJournal.Free;
  inherited Destroy;
end;

class function TAtlasProjectOptionsSession.SiteOf(const AColumn: TAtlasProjectOptionColumn): TAtlasProjectOptionSite;
begin
  Result := Default(TAtlasProjectOptionSite);
  Result.Project := AColumn.Project;
  Result.IsBase := AColumn.IsBase;
  if not AColumn.IsBase then
  begin
    Result.Config := AColumn.Config;
    Result.Platform := AColumn.Platform;
  end;
end;

class function TAtlasProjectOptionsSession.SameSite(const A, B: TAtlasProjectOptionSite): Boolean;
begin
  Result := SameText(A.Project, B.Project) and (A.IsBase = B.IsBase) and SameText(A.Config, B.Config)
    and SameText(A.Platform, B.Platform);
end;

function TAtlasProjectOptionsSession.IsSite(const ASite: TAtlasProjectOptionSite): Boolean;
begin
  Result := FStore.Assigned and (ASite.IsBase or (ASite.Config <> '')) and FStore.HasSite(ASite);
end;

function TAtlasProjectOptionsSession.HasSite(const ASite: TAtlasProjectOptionSite): Boolean;
begin
  Result := IsSite(ASite);
end;

function TAtlasProjectOptionsSession.IsOwn(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
var
  mValue: string;
begin
  mValue := '';
  Result := (AOption <> '') and IsSite(ASite) and FStore.OwnValue(ASite, AOption, mValue);
end;

function TAtlasProjectOptionsSession.IndexOf(const ASite: TAtlasProjectOptionSite; const AOption: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to FJournal.Count - 1 do
  begin
    if SameSite(FJournal[mIndex].Site, ASite) and SameText(FJournal[mIndex].Option, AOption) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasProjectOptionsSession.Remember(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
var
  mEntry: TAtlasProjectOptionJournalEntry;
  mValue: string;
begin
  Result := IndexOf(ASite, AOption) < 0;
  if not Result then
  begin
    Exit;
  end;
  mEntry := Default(TAtlasProjectOptionJournalEntry);
  mEntry.Site := ASite;
  mEntry.Option := AOption;
  mValue := '';
  mEntry.HadOwn := FStore.OwnValue(ASite, AOption, mValue);
  if mEntry.HadOwn then
  begin
    mEntry.Original := mValue;
  end;
  FJournal.Add(mEntry);
end;

/// <summary>Scheitert das Schreiben, kommt ein in diesem Aufruf angelegter Eintrag wieder weg.</summary>
procedure TAtlasProjectOptionsSession.Forget(ANew: Boolean);
begin
  if ANew then
  begin
    FJournal.Delete(FJournal.Count - 1);
  end;
end;

function TAtlasProjectOptionsSession.SetValue(const ASite: TAtlasProjectOptionSite;
  const AOption, AValue: string): Boolean;
var
  mNew: Boolean;
begin
  Result := False;
  if (AOption = '') or not IsSite(ASite) then
  begin
    Exit;
  end;
  mNew := Remember(ASite, AOption);
  Result := FStore.Write(ASite, AOption, AValue);
  if not Result then
  begin
    Forget(mNew);
  end;
end;

function TAtlasProjectOptionsSession.ResetValue(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
var
  mNew: Boolean;
begin
  Result := False;
  if (AOption = '') or not IsSite(ASite) then
  begin
    Exit;
  end;
  mNew := Remember(ASite, AOption);
  Result := FStore.Remove(ASite, AOption);
  if not Result then
  begin
    Forget(mNew);
  end;
end;

/// <summary>Tiefe Kopie der Zeilen, damit die Überlagerung die Antwort des Aufrufers nicht ändert.</summary>
function CopyRows(const ARows: TAtlasProjectOptionRows): TAtlasProjectOptionRows;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    Result[mIndex] := ARows[mIndex];
    Result[mIndex].Cells := Copy(ARows[mIndex].Cells);
  end;
end;

/// <summary>Weichen die vorhandenen Zellen der Zeile voneinander ab?</summary>
function CellsDiffer(const ACells: TArray<TAtlasProjectOptionCell>): Boolean;
var
  mCell: TAtlasProjectOptionCell;
  mFirst: string;
  mSeen: Boolean;
begin
  Result := False;
  mSeen := False;
  mFirst := '';
  for mCell in ACells do
  begin
    if not mCell.Present then
    begin
      Continue;
    end;
    if not mSeen then
    begin
      mFirst := mCell.Value;
      mSeen := True;
    end
    else if mCell.Value <> mFirst then
    begin
      Result := True;
    end;
  end;
end;

function TAtlasProjectOptionsSession.FindRow(const AView: TAtlasProjectOptionsView; const AOption: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AView.Rows) do
  begin
    if SameText(AView.Rows[mIndex].Name, AOption) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

// Je Eintrag alle Spalten desselben Projekts neu lesen: Auch erbende Ebenen zeigen den Wert aus der IDE, nicht
// den Plattenstand. Pending nur an der selbst geänderten Ebene.
function TAtlasProjectOptionsSession.Overlay(const AView: TAtlasProjectOptionsView): TAtlasProjectOptionsView;
var
  mEntry: TAtlasProjectOptionJournalEntry;
begin
  Result := AView;
  Result.Columns := Copy(AView.Columns);
  Result.Rows := CopyRows(AView.Rows);
  if not FStore.Assigned then
  begin
    Exit;
  end;
  for mEntry in FJournal do
  begin
    OverlayEntry(Result, mEntry);
  end;
end;

procedure TAtlasProjectOptionsSession.OverlayEntry(var AView: TAtlasProjectOptionsView;
  const AEntry: TAtlasProjectOptionJournalEntry);
var
  mColumn, mRow: Integer;
begin
  mRow := FindRow(AView, AEntry.Option);
  for mColumn := 0 to High(AView.Columns) do
  begin
    if OverlaysColumn(SiteOf(AView.Columns[mColumn]), AEntry) then
    begin
      OverlayCell(AView, mRow, mColumn, AEntry);
    end;
  end;
  if mRow >= 0 then
  begin
    AView.Rows[mRow].Differs := CellsDiffer(AView.Rows[mRow].Cells);
  end;
end;

function TAtlasProjectOptionsSession.OverlaysColumn(const ASite: TAtlasProjectOptionSite;
  const AEntry: TAtlasProjectOptionJournalEntry): Boolean;
begin
  Result := SameText(ASite.Project, AEntry.Site.Project) and (ASite.IsBase or (ASite.Config <> ''))
    and FStore.HasSite(ASite);
end;

/// <summary>Zeile einer Option, die die Antwort des Servers nicht kennt, unter „Sonstige“ anhängen.</summary>
function AppendOtherRow(var AView: TAtlasProjectOptionsView; const AOption, AValue: string): Integer;
var
  mNewRow: TAtlasProjectOptionRow;
begin
  mNewRow := Default(TAtlasProjectOptionRow);
  mNewRow.Name := AOption;
  mNewRow.Group := TAtlasProjectOptionGroup.Other;
  mNewRow.IsList := AValue.Contains(';');
  SetLength(mNewRow.Cells, Length(AView.Columns));
  AView.Rows := AView.Rows + [mNewRow];
  Result := High(AView.Rows);
end;

procedure TAtlasProjectOptionsSession.OverlayCell(var AView: TAtlasProjectOptionsView; var ARow: Integer;
  AColumn: Integer; const AEntry: TAtlasProjectOptionJournalEntry);
var
  mSite: TAtlasProjectOptionSite;
  mValue: string;
  mFound: Boolean;
begin
  mSite := SiteOf(AView.Columns[AColumn]);
  // Nirgends gesetzt ist etwas anderes als auf '' gesetzt: Die Zelle ist dann nicht vorhanden.
  mValue := '';
  mFound := FStore.Effective(mSite, AEntry.Option, mValue);
  if not mFound then
  begin
    mValue := '';
  end;
  if ARow < 0 then
  begin
    if not mFound then
    begin
      Exit;
    end;
    ARow := AppendOtherRow(AView, AEntry.Option, mValue);
  end;
  if AColumn >= Length(AView.Rows[ARow].Cells) then
  begin
    SetLength(AView.Rows[ARow].Cells, Length(AView.Columns));
  end;
  AView.Rows[ARow].Cells[AColumn].Present := mFound;
  AView.Rows[ARow].Cells[AColumn].Value := mValue;
  if SameSite(mSite, AEntry.Site) then
  begin
    AView.Rows[ARow].Cells[AColumn].Pending := True;
  end;
end;

function TAtlasProjectOptionsSession.HasPending: Boolean;
begin
  Result := FJournal.Count > 0;
end;

function TAtlasProjectOptionsSession.PendingProjects: TArray<string>;
var
  mEntry: TAtlasProjectOptionJournalEntry;
  mProject: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mEntry in FJournal do
  begin
    mKnown := False;
    for mProject in Result do
    begin
      if SameText(mProject, mEntry.Site.Project) then
      begin
        mKnown := True;
      end;
    end;
    if not mKnown then
    begin
      Result := Result + [mEntry.Site.Project];
    end;
  end;
end;

procedure TAtlasProjectOptionsSession.DropProject(const AProject: string);
var
  mIndex: Integer;
begin
  for mIndex := FJournal.Count - 1 downto 0 do
  begin
    if SameText(FJournal[mIndex].Site.Project, AProject) then
    begin
      FJournal.Delete(mIndex);
    end;
  end;
end;

function TAtlasProjectOptionsSession.Save: Boolean;
var
  mProject: string;
begin
  Result := FStore.Assigned;
  if not Result then
  begin
    Exit;
  end;
  for mProject in PendingProjects do
  begin
    if FStore.Save(mProject) then
    begin
      DropProject(mProject);
    end
    else
    begin
      Result := False;
    end;
  end;
end;

function TAtlasProjectOptionsSession.Discard: Boolean;
var
  mIndex: Integer;
  mEntry: TAtlasProjectOptionJournalEntry;
  mDone: Boolean;
begin
  Result := FStore.Assigned;
  if not Result then
  begin
    Exit;
  end;
  for mIndex := FJournal.Count - 1 downto 0 do
  begin
    mEntry := FJournal[mIndex];
    if mEntry.HadOwn then
    begin
      mDone := FStore.Write(mEntry.Site, mEntry.Option, mEntry.Original);
    end
    else
    begin
      mDone := FStore.Remove(mEntry.Site, mEntry.Option);
    end;
    if mDone then
    begin
      FJournal.Delete(mIndex);
    end
    else
    begin
      Result := False;
    end;
  end;
end;

end.
