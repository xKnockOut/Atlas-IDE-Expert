/// <summary>Abläufe des Beiseitelegens: ablegen, wieder anwenden, umbenennen, verwerfen und zurückholen.</summary>
/// <remarks>
/// Block beiseitelegen (#898), ohne VCL und Open Tools API:
/// - Take legt den Block zuerst ab und setzt ihn erst dann im Puffer zurück; scheitert das Ablegen, bleibt er im
///   Quelltext, scheitert das Zurücksetzen, verschwindet der Eintrag wieder. So geht der Block nie verloren. Die
///   Revision der Arbeitskopie kommt danach im Hintergrund dazu.
/// - Apply sucht die Stelle im jetzigen Text (Umgebung und alter Stand, auch verschoben) und setzt den Block als einen
///   Rückgängig-Schritt ein; danach verlässt er die Liste. Passt die Stelle nicht mehr, zeigt Atlas beide Stände zum
///   Übernehmen von Hand, und der Eintrag bleibt.
/// Jeder Ablauf liefert den Hinweis für die Statuszeile. Ablage, Editor und Dialoge reicht die Shell als
/// TAtlasShelfServices herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.Flow;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Editor.LineChanges.Shelf,
  Atlas.IDE.VersionControl.Shelf.Contract;

type
  /// <summary>Setzt AEdit in AFileName ein (ein Rückgängig-Schritt AAction); '' oder die Meldung, warum
  /// nicht.</summary>
  TAtlasShelfEditFunc = reference to function(const AFileName: string; const AEdit: TAtlasLineEdit;
    const AAction: string): string;

  /// <summary>Fragt einen Text ab; AValue ist die Vorgabe und das Ergebnis. False bei Abbruch.</summary>
  TAtlasShelfAskFunc = reference to function(const ATitle, ALabel: string; var AValue: string): Boolean;

  /// <summary>Was das Beiseitelegen von außen braucht.</summary>
  TAtlasShelfServices = record
    /// <summary>Ablage der geöffneten Projektgruppe.</summary>
    Store: IAtlasShelfStore;
    /// <summary>Datei der geöffneten Projektgruppe; '' ohne.</summary>
    Group: TFunc<string>;
    /// <summary>Jetziger Text einer Datei: Puffer, sonst Platte; '' wenn sie fehlt.</summary>
    CurrentText: TFunc<string, string>;
    /// <summary>Methode um die Zeile (ab 1) einer Datei; '' außerhalb.</summary>
    MethodAt: TFunc<string, Integer, string>;
    /// <summary>Holt im Hintergrund die Revision der Arbeitskopie einer Datei.</summary>
    LoadRevision: TProc<string, TProc<string>>;
    /// <summary>Vergleichsbasis in Worten.</summary>
    BaseText: TFunc<string, string>;
    /// <summary>Textänderung im Editor.</summary>
    ApplyEdit: TAtlasShelfEditFunc;
    /// <summary>Zeigt die Zeile (ab 1) einer Datei im Editor; False, wenn das nicht geht.</summary>
    ShowPlace: TFunc<string, Integer, Boolean>;
    /// <summary>Zeigt zwei Texte als Zeilenvergleich: Titel, alt, neu.</summary>
    Compare: TProc<string, string, string>;
    /// <summary>Fragt den Namen ab.</summary>
    Ask: TAtlasShelfAskFunc;
    /// <summary>Eine Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

  /// <summary>Abläufe des Beiseitelegens.</summary>
  TAtlasShelfFlow = class
  private
    FServices: TAtlasShelfServices;
    /// <summary>Jetziger Stand des Eintrags AId; False, wenn er nicht mehr in der Ablage liegt.</summary>
    function Find(const AId: string; out AEntry: TAtlasShelfEntry): Boolean;
    /// <summary>Trägt die Revision ARevision beim Eintrag AId nach und ruft AChanged.</summary>
    procedure RevisionArrived(const AId, ARevision: string; const AChanged: TProc);
    /// <summary>Setzt den Block AEntry mit AEdit ein und nimmt ihn aus der Liste.</summary>
    function Insert(const AEntry: TAtlasShelfEntry; const AEdit: TAtlasLineEdit): string;
  public
    /// <summary>Abläufe über die Dienste AServices; laufende Antworten eines früheren Objekts verfallen.</summary>
    constructor Create(const AServices: TAtlasShelfServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Legt AHunk aus AFileName (Vergleichsbasis ABase) ab und setzt ihn mit ARevert zurück; AChanged meldet
    /// jede Änderung der Liste. False, wenn der Block im Quelltext bleibt.</summary>
    function Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk; const ARevert: TFunc<Boolean>;
      const AChanged: TProc): Boolean;
    /// <summary>Setzt AEntry wieder in den Quelltext ein.</summary>
    function Apply(const AEntry: TAtlasShelfEntry): string;
    /// <summary>Zeigt die Stelle von AEntry im Editor.</summary>
    function ShowPlace(const AEntry: TAtlasShelfEntry): string;
    /// <summary>Fragt nach einem Namen für AEntry.</summary>
    function Rename(const AEntry: TAtlasShelfEntry): string;
    /// <summary>Löscht AEntry; Undo holt ihn zurück.</summary>
    function Discard(const AEntry: TAtlasShelfEntry): string;
    /// <summary>Holt den zuletzt entfernten Eintrag zurück.</summary>
    function Undo: string;
    /// <summary>Dienste, mit denen die Abläufe arbeiten.</summary>
    property Services: TAtlasShelfServices read FServices;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts,
  Atlas.IDE.VersionControl.Shelf.Hosting.View;

var
  /// <summary>Wechselt mit jedem Objekt: Eine Antwort im Hintergrund prüft sie, bevor sie es anfasst.</summary>
  GGeneration: Integer;

/// <summary>Kurzform für die Ansichtstexte.</summary>
function UiText(AId: TAtlasShelfTextId): string;
begin
  Result := TAtlasShelfTexts.Text(AId);
end;

{ TAtlasShelfFlow }

constructor TAtlasShelfFlow.Create(const AServices: TAtlasShelfServices);
begin
  inherited Create;
  Inc(GGeneration);
  FServices := AServices;
end;

destructor TAtlasShelfFlow.Destroy;
begin
  Inc(GGeneration);
  inherited Destroy;
end;

function TAtlasShelfFlow.Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
  const ARevert: TFunc<Boolean>; const AChanged: TProc): Boolean;
var
  mEntry: TAtlasShelfEntry;
  mChanged: TProc;
  mGeneration: Integer;
begin
  mEntry := Default(TAtlasShelfEntry);
  mEntry.FileName := AFileName;
  mEntry.Base := ABase;
  mEntry.Method := FServices.MethodAt(AFileName, AHunk.Line + 1);
  mEntry.Hunk := AHunk;
  Result := FServices.Store.Add(mEntry);
  if not Result then
  begin
    FServices.Message(UiText(TAtlasShelfTextId.NotStored));
    Exit;
  end;
  Result := ARevert();
  if not Result then
  begin
    // Der Block steht noch im Quelltext: Der Eintrag wäre doppelt.
    FServices.Store.Drop(mEntry);
    Exit;
  end;
  FServices.Message(TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Taken, [TAtlasShelfView.Title(mEntry)]));
  mChanged := AChanged;
  mGeneration := GGeneration;
  FServices.LoadRevision(AFileName,
    procedure(ARevision: string)
    begin
      if mGeneration = GGeneration then
      begin
        RevisionArrived(mEntry.Id, ARevision, mChanged);
      end;
    end);
  AChanged();
end;

function TAtlasShelfFlow.Find(const AId: string; out AEntry: TAtlasShelfEntry): Boolean;
var
  mEntry: TAtlasShelfEntry;
begin
  Result := False;
  AEntry := Default(TAtlasShelfEntry);
  for mEntry in FServices.Store.Entries do
  begin
    if mEntry.Id = AId then
    begin
      AEntry := mEntry;
      Result := True;
    end;
  end;
end;

procedure TAtlasShelfFlow.RevisionArrived(const AId, ARevision: string; const AChanged: TProc);
var
  mEntry: TAtlasShelfEntry;
begin
  // Der Eintrag kann inzwischen einen Namen haben oder fort sein.
  if (ARevision <> '') and Find(AId, mEntry) then
  begin
    mEntry.Revision := ARevision;
    FServices.Store.Update(mEntry);
    AChanged();
  end;
end;

function TAtlasShelfFlow.Apply(const AEntry: TAtlasShelfEntry): string;
var
  mText, mLineBreak, mFile: string;
  mLines: TArray<string>;
  mEdit: TAtlasLineEdit;
  mSides: TAtlasShelfSides;
begin
  mFile := ExtractFileName(AEntry.FileName);
  mText := FServices.CurrentText(AEntry.FileName);
  if mText = '' then
  begin
    Exit(TAtlasShelfTexts.Fmt(TAtlasShelfTextId.FileMissing, [mFile]));
  end;
  mLines := TTextLines.SplitLines(mText, mLineBreak);
  if mLineBreak = '' then
  begin
    mLineBreak := sLineBreak;
  end;
  if TAtlasHunkShelf.Reapply(AEntry.Hunk, mLines, mLineBreak, mEdit) <> TAtlasShelfFit.Conflict then
  begin
    Exit(Insert(AEntry, mEdit));
  end;
  mSides := TAtlasShelfView.Conflict(AEntry, mLines);
  FServices.Compare(TAtlasShelfTexts.Fmt(TAtlasShelfTextId.ConflictTitle, [mFile]),
    string.Join(#10, mSides.Current), string.Join(#10, mSides.Shelved));
  Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Conflict, [mFile]);
end;

function TAtlasShelfFlow.Insert(const AEntry: TAtlasShelfEntry; const AEdit: TAtlasLineEdit): string;
begin
  Result := FServices.ApplyEdit(AEntry.FileName, AEdit, UiText(TAtlasShelfTextId.EditAction));
  if Result <> '' then
  begin
    Exit;
  end;
  FServices.ShowPlace(AEntry.FileName, AEdit.StartLine + 1);
  if not FServices.Store.Remove(AEntry) then
  begin
    Exit(UiText(TAtlasShelfTextId.NotRemoved));
  end;
  Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Applied, [ExtractFileName(AEntry.FileName), AEdit.StartLine + 1]);
end;

function TAtlasShelfFlow.ShowPlace(const AEntry: TAtlasShelfEntry): string;
begin
  Result := '';
  if not FServices.ShowPlace(AEntry.FileName, AEntry.Hunk.Line + 1) then
  begin
    Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.NotShown, [ExtractFileName(AEntry.FileName)]);
  end;
end;

function TAtlasShelfFlow.Rename(const AEntry: TAtlasShelfEntry): string;
var
  mEntry: TAtlasShelfEntry;
  mName: string;
begin
  Result := '';
  mName := AEntry.Name;
  if not FServices.Ask(UiText(TAtlasShelfTextId.RenameTitle), UiText(TAtlasShelfTextId.RenameLabel), mName) then
  begin
    Exit;
  end;
  // Während der Frage kann die Revision dazugekommen sein.
  if Find(AEntry.Id, mEntry) then
  begin
    mEntry.Name := Trim(mName);
  end;
  if not FServices.Store.Update(mEntry) then
  begin
    Result := UiText(TAtlasShelfTextId.NotRenamed);
  end;
end;

function TAtlasShelfFlow.Discard(const AEntry: TAtlasShelfEntry): string;
begin
  Result := '';
  if not FServices.Store.Remove(AEntry) then
  begin
    Result := UiText(TAtlasShelfTextId.NotRemoved);
  end;
end;

function TAtlasShelfFlow.Undo: string;
begin
  Result := '';
  if not FServices.Store.Undo then
  begin
    Result := UiText(TAtlasShelfTextId.NotUndone);
  end;
end;

end.
