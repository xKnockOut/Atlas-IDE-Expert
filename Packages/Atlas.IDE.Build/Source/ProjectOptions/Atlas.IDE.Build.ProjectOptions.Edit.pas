unit Atlas.IDE.Build.ProjectOptions.Edit;

// Projektoptionen bearbeiten (#3875), Kern ohne Open Tools API und ohne VCL: Ebene einer Spalte, Schreiben über
// den Schreibvertrag, Journal der Originalwerte (Verwerfen) und Überlagerung der Serverantwort. Der Server liest
// die .dproj von der Platte und liefert bis zum Speichern den alten Stand; darum legt die Sitzung über jede
// Antwort die Werte, die sie über den Vertrag aus der IDE zurückliest.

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
    function IsSite(const ASite: TAtlasProjectOptionSite): Boolean;
    function IndexOf(const ASite: TAtlasProjectOptionSite; const AOption: string): Integer;
    procedure Remember(const ASite: TAtlasProjectOptionSite; const AOption: string);
  public
    constructor Create(const AStore: TAtlasProjectOptionsStore);
    destructor Destroy; override;
    /// <summary>Ebene, für die die Spalte steht.</summary>
    class function SiteOf(const AColumn: TAtlasProjectOptionColumn): TAtlasProjectOptionSite; static;
    /// <summary>Gleiche Ebene (Projekt ohne Beachtung der Groß- und Kleinschreibung)?</summary>
    class function SameSite(const A, B: TAtlasProjectOptionSite): Boolean; static;
    /// <summary>Wert genau auf der Ebene setzen; False ohne Ebene oder wenn das Schreiben scheitert.</summary>
    function SetValue(const ASite: TAtlasProjectOptionSite; const AOption, AValue: string): Boolean;
    /// <summary>Eigenen Wert der Ebene entfernen; danach gilt der geerbte.</summary>
    function ResetValue(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
    /// <summary>Antwort des Servers mit den Werten aus der IDE für alle ungespeicherten Zellen.</summary>
    function Overlay(const AView: TAtlasProjectOptionsView): TAtlasProjectOptionsView;
    function HasPending: Boolean;
    /// <summary>Projekte mit ungespeicherten Änderungen, ohne Doppelte.</summary>
    function PendingProjects: TArray<string>;
    /// <summary>Jedes geänderte Projekt einmal speichern; danach ist das Journal leer.</summary>
    function Save: Boolean;
    /// <summary>Journal rückwärts: Originalwert zurückschreiben bzw. neuen eigenen Wert entfernen.</summary>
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

procedure TAtlasProjectOptionsSession.Remember(const ASite: TAtlasProjectOptionSite; const AOption: string);
var
  mEntry: TAtlasProjectOptionJournalEntry;
  mValue: string;
begin
  if IndexOf(ASite, AOption) >= 0 then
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

function TAtlasProjectOptionsSession.SetValue(const ASite: TAtlasProjectOptionSite;
  const AOption, AValue: string): Boolean;
begin
  Result := False;
  if (AOption = '') or not IsSite(ASite) then
  begin
    Exit;
  end;
  Remember(ASite, AOption);
  Result := FStore.Write(ASite, AOption, AValue);
end;

function TAtlasProjectOptionsSession.ResetValue(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
begin
  Result := False;
  if (AOption = '') or not IsSite(ASite) then
  begin
    Exit;
  end;
  Remember(ASite, AOption);
  Result := FStore.Remove(ASite, AOption);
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

function TAtlasProjectOptionsSession.Overlay(const AView: TAtlasProjectOptionsView): TAtlasProjectOptionsView;
var
  mEntry: TAtlasProjectOptionJournalEntry;
  mColumn, mRow, mIndex: Integer;
  mValue: string;
  mNewRow: TAtlasProjectOptionRow;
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
    mColumn := -1;
    for mIndex := 0 to High(Result.Columns) do
    begin
      if SameSite(SiteOf(Result.Columns[mIndex]), mEntry.Site) then
      begin
        mColumn := mIndex;
      end;
    end;
    mValue := '';
    if (mColumn < 0) or not FStore.Effective(mEntry.Site, mEntry.Option, mValue) then
    begin
      Continue;
    end;
    mRow := -1;
    for mIndex := 0 to High(Result.Rows) do
    begin
      if SameText(Result.Rows[mIndex].Name, mEntry.Option) then
      begin
        mRow := mIndex;
      end;
    end;
    if mRow < 0 then
    begin
      mNewRow := Default(TAtlasProjectOptionRow);
      mNewRow.Name := mEntry.Option;
      mNewRow.Group := TAtlasProjectOptionGroup.Other;
      mNewRow.IsList := mValue.Contains(';');
      SetLength(mNewRow.Cells, Length(Result.Columns));
      Result.Rows := Result.Rows + [mNewRow];
      mRow := High(Result.Rows);
    end;
    if mColumn >= Length(Result.Rows[mRow].Cells) then
    begin
      SetLength(Result.Rows[mRow].Cells, Length(Result.Columns));
    end;
    Result.Rows[mRow].Cells[mColumn].Present := True;
    Result.Rows[mRow].Cells[mColumn].Value := mValue;
    Result.Rows[mRow].Cells[mColumn].Pending := True;
    Result.Rows[mRow].Differs := CellsDiffer(Result.Rows[mRow].Cells);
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
    if not FStore.Save(mProject) then
    begin
      Result := False;
    end;
  end;
  if Result then
  begin
    FJournal.Clear;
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
    if not mDone then
    begin
      Result := False;
    end;
  end;
  FJournal.Clear;
end;

end.
