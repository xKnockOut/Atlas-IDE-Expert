/// <summary>Abläufe des Beiseitelegens: ablegen, wieder anwenden, umbenennen, verwerfen und zurückholen.</summary>
/// <remarks>
/// Block beiseitelegen (#898), ohne VCL und Open Tools API:
/// - Take legt den Block zuerst ab und setzt ihn erst dann im Puffer zurück; scheitert das Ablegen, bleibt er im
///   Quelltext, scheitert das Zurücksetzen, verschwindet der Eintrag wieder. So geht der Block nie verloren. Die
///   Revision der Arbeitskopie kommt danach im Hintergrund dazu.
/// - Apply sucht die Stelle im jetzigen Text (Umgebung und alter Stand, auch verschoben) und setzt den Block als einen
///   Rückgängig-Schritt ein; danach verlässt er die Liste. Passt die Stelle nicht mehr, zeigt Atlas beide Stände zum
///   Übernehmen von Hand, und der Eintrag bleibt.
/// Jeder Ablauf liefert den Hinweis für die Statuszeile als TAtlasShelfNotice; die Worte dazu findet das Fenster.
/// Ablage, Editor und Dialoge reicht die Shell als TAtlasShelfServices herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Providers.Flow;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract.Flow;

type
  /// <summary>Abläufe des Beiseitelegens.</summary>
  TAtlasShelfFlow = class(TInterfacedObject, IAtlasShelfFlow)
  private type
    /// <summary>Lebenszeichen: Eine Antwort im Hintergrund prüft es, bevor sie die Abläufe anfasst.</summary>
    TLife = class(TInterfacedObject)
    private
      FEnded: Boolean;
    public
      /// <summary>Die Abläufe sind freigegeben.</summary>
      property Ended: Boolean read FEnded write FEnded;
    end;
  private
    FServices: TAtlasShelfServices;
    FLife: TLife;
    /// <summary>Hält FLife am Leben.</summary>
    FLifeRef: IInterface;
    /// <summary>Trägt die Revision ARevision bei AEntry nach und ruft AChanged.</summary>
    procedure RevisionArrived(const AEntry: TAtlasShelfEntry; const ARevision: string; const AChanged: TProc);
    /// <summary>Setzt den Block AEntry mit AEdit ein und nimmt ihn aus der Liste.</summary>
    function Insert(const AEntry: TAtlasShelfEntry; const AEdit: TAtlasLineEdit): TAtlasShelfNotice;
  public
    /// <summary>Abläufe über die Dienste AServices.</summary>
    constructor Create(const AServices: TAtlasShelfServices);
    /// <summary>Laufende Antworten verfallen.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk; const ARevert: TFunc<Boolean>;
      const AChanged: TProc): Boolean;
    /// <inheritdoc/>
    function Apply(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <inheritdoc/>
    function ShowPlace(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <inheritdoc/>
    function Rename(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <inheritdoc/>
    function Discard(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <inheritdoc/>
    function Undo: TAtlasShelfNotice;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.IDE.VersionControl.Shelf.Internals.Conflict;

/// <summary>Ergebnis AKind zu AEntry.</summary>
function NoticeOf(AKind: TAtlasShelfNoticeKind; const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
begin
  Result := Default(TAtlasShelfNotice);
  Result.Kind := AKind;
  Result.Entry := AEntry;
end;

{ TAtlasShelfFlow }

constructor TAtlasShelfFlow.Create(const AServices: TAtlasShelfServices);
begin
  inherited Create;
  FLife := TLife.Create;
  FLifeRef := FLife;
  FServices := AServices;
end;

destructor TAtlasShelfFlow.Destroy;
begin
  FLife.Ended := True;
  inherited Destroy;
end;

function TAtlasShelfFlow.Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
  const ARevert: TFunc<Boolean>; const AChanged: TProc): Boolean;
var
  mEntry: TAtlasShelfEntry;
  mChanged: TProc;
  mLife: TLife;
  mLifeRef: IInterface;
begin
  mEntry := Default(TAtlasShelfEntry);
  mEntry.FileName := AFileName;
  mEntry.Base := ABase;
  mEntry.Method := FServices.MethodAt(AFileName, AHunk.Line + 1);
  mEntry.Hunk := AHunk;
  Result := FServices.Store.Add(mEntry);
  if not Result then
  begin
    FServices.Tell(NoticeOf(TAtlasShelfNoticeKind.NotStored, mEntry));
    Exit;
  end;
  Result := ARevert();
  if not Result then
  begin
    // Der Block steht noch im Quelltext: Der Eintrag wäre doppelt.
    FServices.Store.Drop(mEntry);
    Exit;
  end;
  FServices.Tell(NoticeOf(TAtlasShelfNoticeKind.Taken, mEntry));
  mChanged := AChanged;
  mLife := FLife;
  mLifeRef := FLifeRef;
  FServices.LoadRevision(AFileName, ABase,
    procedure(ARevision: string)
    begin
      // mLifeRef hält das Lebenszeichen, auch wenn die Abläufe inzwischen freigegeben sind.
      if (mLifeRef <> nil) and not mLife.Ended then
      begin
        RevisionArrived(mEntry, ARevision, mChanged);
      end;
    end);
  AChanged();
end;

procedure TAtlasShelfFlow.RevisionArrived(const AEntry: TAtlasShelfEntry; const ARevision: string;
  const AChanged: TProc);
var
  mEntry: TAtlasShelfEntry;
begin
  // Der Eintrag kann inzwischen einen Namen haben oder fort sein.
  mEntry := AEntry;
  if (ARevision <> '') and FServices.Store.Reload(mEntry) then
  begin
    mEntry.Revision := ARevision;
    FServices.Store.Update(mEntry);
    AChanged();
  end;
end;

function TAtlasShelfFlow.Apply(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
var
  mText, mLineBreak: string;
  mLines: TArray<string>;
  mEdit: TAtlasLineEdit;
  mSides: TAtlasShelfSides;
begin
  if not FServices.CurrentText(AEntry.FileName, mText) then
  begin
    Exit(NoticeOf(TAtlasShelfNoticeKind.FileMissing, AEntry));
  end;
  mLines := TTextLines.SplitForInsert(mText, mLineBreak);
  if TAtlasHunkShelf.Reapply(AEntry.Hunk, mLines, mLineBreak, mEdit) <> TAtlasShelfFit.Conflict then
  begin
    Exit(Insert(AEntry, mEdit));
  end;
  mSides := TAtlasShelfConflict.Sides(AEntry.Hunk, mLines);
  FServices.Compare(AEntry.FileName, string.Join(#10, mSides.Current), string.Join(#10, mSides.Shelved));
  Result := NoticeOf(TAtlasShelfNoticeKind.Conflict, AEntry);
end;

function TAtlasShelfFlow.Insert(const AEntry: TAtlasShelfEntry; const AEdit: TAtlasLineEdit): TAtlasShelfNotice;
var
  mError: string;
begin
  mError := FServices.ApplyEdit(AEntry.FileName, AEdit);
  if mError <> '' then
  begin
    Result := NoticeOf(TAtlasShelfNoticeKind.EditFailed, AEntry);
    Result.Error := mError;
    Exit;
  end;
  FServices.ShowPlace(AEntry.FileName, AEdit.StartLine + 1);
  if not FServices.Store.Remove(AEntry) then
  begin
    Exit(NoticeOf(TAtlasShelfNoticeKind.NotRemoved, AEntry));
  end;
  Result := NoticeOf(TAtlasShelfNoticeKind.Applied, AEntry);
  Result.Line := AEdit.StartLine + 1;
end;

function TAtlasShelfFlow.ShowPlace(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
begin
  Result := Default(TAtlasShelfNotice);
  if not FServices.ShowPlace(AEntry.FileName, AEntry.Hunk.Line + 1) then
  begin
    Result := NoticeOf(TAtlasShelfNoticeKind.NotShown, AEntry);
  end;
end;

function TAtlasShelfFlow.Rename(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
var
  mEntry: TAtlasShelfEntry;
  mName: string;
begin
  Result := Default(TAtlasShelfNotice);
  mName := AEntry.Name;
  if not FServices.Ask(mName) then
  begin
    Exit;
  end;
  // Während der Frage kann die Revision dazugekommen sein.
  mEntry := AEntry;
  FServices.Store.Reload(mEntry);
  mEntry.Name := Trim(mName);
  if not FServices.Store.Update(mEntry) then
  begin
    Result := NoticeOf(TAtlasShelfNoticeKind.NotRenamed, mEntry);
  end;
end;

function TAtlasShelfFlow.Discard(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
begin
  Result := Default(TAtlasShelfNotice);
  if not FServices.Store.Remove(AEntry) then
  begin
    Result := NoticeOf(TAtlasShelfNoticeKind.NotRemoved, AEntry);
  end;
end;

function TAtlasShelfFlow.Undo: TAtlasShelfNotice;
begin
  Result := Default(TAtlasShelfNotice);
  if not FServices.Store.Undo then
  begin
    Result.Kind := TAtlasShelfNoticeKind.NotUndone;
  end;
end;

end.
