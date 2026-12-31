/// <summary>Lesen für das Fenster „Atlas-Lokaler Verlauf“ (#4005): Stände, Dateien des gewählten Stands und ihre
/// Unterschiede, alles im Hintergrund.</summary>
/// <remarks>
/// Unterwegs ist immer höchstens ein Auftrag. Nach jeder Antwort entscheidet Pump, was als Nächstes fehlt: zuerst der
/// Index, dann die Dateien des gewählten Stands, zuletzt portionsweise ihre Zeilenzahlen. Wer schnell durch die Stände
/// blättert, wartet so nie auf Zahlen zu einem Stand, den er schon verlassen hat.
/// - Eine Antwort zählt nur für den Stand und den Ordner, für die sie gefragt wurde.
/// - Beim Wechsel des Ordners und beim Abschalten kommt die Antwort auf einen laufenden Auftrag nie mehr; Reset
///   beginnt deshalb ohne sie neu.
/// - Gemessenes bleibt gemerkt, solange sich weder Version noch jetziger Inhalt ändern.
/// - Ohne eigene Wahl steht die Auswahl immer auf dem neuesten gezeigten Stand.
/// - Ein verstecktes Fenster liest nicht; SetVisible holt es nach.
/// Nur im Hauptthread; ohne VCL und ohne IDE.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Reader;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View;

type
  /// <summary>Leser des Fensters.</summary>
  IAtlasLocalHistoryReader = interface
    ['{7B0F6E0D-3C49-4B52-8C0E-4C5B6F0C7D21}']
    /// <summary>Was das Fenster gerade zeigt.</summary>
    function View: TAtlasLocalHistoryView;
    /// <summary>Das Fenster ist zu sehen bzw. nicht mehr; sichtbar wird neu gelesen.</summary>
    procedure SetVisible(AVisible: Boolean);
    /// <summary>Liest Stände und Dateien neu.</summary>
    procedure Refresh;
    /// <summary>Andere Auswahl oder Suche.</summary>
    procedure SetQuery(const AQuery: TAtlasLocalHistoryQuery);
    /// <summary>Der Benutzer hat den Stand AEntryId gewählt.</summary>
    procedure Select(AEntryId: Integer);
    /// <summary>Ein Befehl läuft bzw. ist fertig.</summary>
    procedure SetBusy(AValue: Boolean);
    /// <summary>Zeigt AText über den Ständen, bis der Benutzer etwas anderes wählt; '' = nichts.</summary>
    procedure ShowMessage(const AText: string; AIsBad: Boolean);
    /// <summary>Beendet den Leser: Danach meldet er nichts mehr.</summary>
    procedure Close;
  end;

  /// <summary>Leser über den Diensten der Shell; lebt, bis die letzte Antwort da ist.</summary>
  TAtlasLocalHistoryReader = class(TInterfacedObject, IAtlasLocalHistoryReader)
  private
    FServices: TAtlasLocalHistoryWindowServices;
    FChanged: TProc;
    FListener: Integer;
    FClosed: Boolean;
    FVisible: Boolean;
    FView: TAtlasLocalHistoryView;
    FIndex: TAtlasLocalHistoryIndex;
    /// <summary>Steigt mit jedem Neubeginn; ältere Antworten zählen nicht.</summary>
    FTurn: Integer;
    /// <summary>Ein Auftrag ist unterwegs.</summary>
    FRunning: Boolean;
    /// <summary>Der Index ist neu zu lesen.</summary>
    FIndexIsOld: Boolean;
    /// <summary>Die Dateien des gewählten Stands sind neu zu lesen.</summary>
    FFilesAreOld: Boolean;
    /// <summary>Der Benutzer hat den Stand selbst gewählt.</summary>
    FChosen: Boolean;
    /// <summary>Puffer, gegen die die gezeigten Dateien gemessen werden.</summary>
    FBuffers: TArray<TAtlasLocalHistoryBuffer>;
    /// <summary>Gemessene Unterschiede nach KeyOf.</summary>
    FMeasured: TDictionary<string, TAtlasLocalHistoryMeasure>;
    { IAtlasLocalHistoryReader }
    /// <inheritdoc/>
    function View: TAtlasLocalHistoryView;
    /// <inheritdoc/>
    procedure SetVisible(AVisible: Boolean);
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    procedure SetQuery(const AQuery: TAtlasLocalHistoryQuery);
    /// <inheritdoc/>
    procedure Select(AEntryId: Integer);
    /// <inheritdoc/>
    procedure SetBusy(AValue: Boolean);
    /// <inheritdoc/>
    procedure ShowMessage(const AText: string; AIsBad: Boolean);
    /// <inheritdoc/>
    procedure Close;
    /// <summary>Meldet dem Fenster eine Änderung.</summary>
    procedure Changed;
    /// <summary>Neues aus dem Verlauf: gleicher Ordner oder ein anderer Zustand.</summary>
    procedure HistoryChanged;
    /// <summary>Beginnt für den jetzigen Ordner neu.</summary>
    procedure Reset;
    /// <summary>Beginnt den nächsten nötigen Auftrag.</summary>
    procedure Pump;
    /// <summary>Führt AWork im Hintergrund aus und danach ADone, wenn der Auftrag noch zählt. AError steht nach einer
    /// Ausnahme im Leser.</summary>
    procedure Work(const AWork: TProc<IAtlasLocalHistory>; const ADone: TProc<string>);
    /// <summary>Liest den Index.</summary>
    procedure ReadIndex;
    /// <summary>Liest die Dateien des gewählten Stands.</summary>
    procedure ReadFiles;
    /// <summary>Misst die nächsten Dateien; False, wenn alle gemessen sind.</summary>
    function MeasureFiles: Boolean;
    /// <summary>Bestimmt die gezeigten Stände und die Auswahl neu.</summary>
    procedure ShowEntries;
    /// <summary>Wählt AEntryId und verlangt seine Dateien.</summary>
    procedure Choose(AEntryId: Integer);
    /// <summary>Übernimmt gemerkte Unterschiede in FView.Files.</summary>
    procedure FillMeasured;
    /// <summary>Übernimmt die ersten ACount gemessenen Dateien aus ARows, in der Reihenfolge von FView.Files, und merkt
    /// sie sich.</summary>
    procedure TakeMeasured(const ARows: TArray<TAtlasLocalHistoryFileRow>; ACount: Integer);
    /// <summary>Schlüssel eines Unterschieds: Datei, Version und jetziger Inhalt.</summary>
    class function KeyOf(const ARow: TAtlasLocalHistoryFileRow): string; static;
  public
    /// <summary>Leser mit den Diensten AServices; AChanged kommt nach jeder Änderung von View.</summary>
    constructor Create(const AServices: TAtlasLocalHistoryWindowServices; const AChanged: TProc);
    destructor Destroy; override;
  end;

implementation

uses
  System.Diagnostics,
  Atlas.IDE.VersionControl.LocalHistory.Contract;

const
  /// <summary>So lange misst ein Auftrag höchstens am Stück; danach zeigt das Fenster den Zwischenstand, und andere
  /// Aufträge an den Verlauf kommen dran.</summary>
  cPortionMs = 100;
  /// <summary>So viele Unterschiede bleiben gemerkt; darüber beginnt der Merker neu.</summary>
  cMeasuredMax = 5000;
  /// <summary>Zustand des Fensters je Zustand des Verlaufs.</summary>
  cPhases: array[TAtlasLocalHistoryAvailability] of TAtlasLocalHistoryPhase = (TAtlasLocalHistoryPhase.Loading,
    TAtlasLocalHistoryPhase.Off, TAtlasLocalHistoryPhase.NoFolder);

/// <summary>Text eines Stands für die Suche: genau der gezeigte.</summary>
function CaptionOf: TAtlasLocalHistoryCaption;
begin
  Result :=
    function(const AEntry: TAtlasLocalHistoryEntry): string
    begin
      Result := TAtlasLocalHistoryCells.Caption(AEntry);
    end;
end;

{ TAtlasLocalHistoryReader }

constructor TAtlasLocalHistoryReader.Create(const AServices: TAtlasLocalHistoryWindowServices; const AChanged: TProc);
begin
  inherited Create;
  FServices := AServices;
  FChanged := AChanged;
  FMeasured := TDictionary<string, TAtlasLocalHistoryMeasure>.Create;
  FListener := FServices.Access.AddListener(
    procedure
    begin
      HistoryChanged;
    end);
  Reset;
end;

destructor TAtlasLocalHistoryReader.Destroy;
begin
  FMeasured.Free;
  inherited Destroy;
end;

procedure TAtlasLocalHistoryReader.Close;
begin
  if not FClosed then
  begin
    FClosed := True;
    FServices.Access.RemoveListener(FListener);
    FServices := Default(TAtlasLocalHistoryWindowServices);
    FChanged := nil;
  end;
end;

function TAtlasLocalHistoryReader.View: TAtlasLocalHistoryView;
begin
  Result := FView;
end;

procedure TAtlasLocalHistoryReader.Changed;
begin
  if Assigned(FChanged) then
  begin
    FChanged();
  end;
end;

procedure TAtlasLocalHistoryReader.SetVisible(AVisible: Boolean);
begin
  FVisible := AVisible;
  if AVisible then
  begin
    Refresh;
  end;
end;

procedure TAtlasLocalHistoryReader.Refresh;
begin
  if not FClosed then
  begin
    HistoryChanged;
  end;
end;

procedure TAtlasLocalHistoryReader.HistoryChanged;
var
  mAvailability: TAtlasLocalHistoryAvailability;
begin
  mAvailability := FServices.Access.Availability;
  if (mAvailability <> TAtlasLocalHistoryAvailability.Ready) or (FServices.Access.Root <> FView.Root) or
    (FView.Phase in [TAtlasLocalHistoryPhase.Off, TAtlasLocalHistoryPhase.NoFolder]) then
  begin
    Reset;
  end;
  FIndexIsOld := True;
  Pump;
end;

procedure TAtlasLocalHistoryReader.Reset;
var
  mQuery: TAtlasLocalHistoryQuery;
begin
  Inc(FTurn);
  FRunning := False;
  FIndexIsOld := True;
  FFilesAreOld := False;
  FChosen := False;
  FBuffers := nil;
  FMeasured.Clear;
  FIndex := Default(TAtlasLocalHistoryIndex);
  mQuery := FView.Query;
  FView := Default(TAtlasLocalHistoryView);
  FView.Query := mQuery;
  FView.Phase := cPhases[FServices.Access.Availability];
  FView.Root := FServices.Access.Root;
  FView.NowUtc := FServices.UtcNow();
  Changed;
end;

procedure TAtlasLocalHistoryReader.Pump;
begin
  if not FClosed and FVisible and not FRunning and
    (FServices.Access.Availability = TAtlasLocalHistoryAvailability.Ready) then
  begin
    if FIndexIsOld then
    begin
      ReadIndex;
    end
    else if FFilesAreOld then
    begin
      ReadFiles;
    end
    else
    begin
      MeasureFiles;
    end;
  end;
end;

procedure TAtlasLocalHistoryReader.Work(const AWork: TProc<IAtlasLocalHistory>; const ADone: TProc<string>);
var
  mKeep: IInterface;
  mWork: TProc<IAtlasLocalHistory>;
  mDone: TProc<string>;
  mTurn: Integer;
  mError: string;
begin
  mKeep := Self;
  mWork := AWork;
  mDone := ADone;
  mTurn := FTurn;
  mError := '';
  FRunning := FServices.Access.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      try
        mWork(AHistory);
      except
        on E: Exception do
        begin
          mError := E.Message;
        end;
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and not FClosed and (mTurn = FTurn) then
      begin
        FRunning := False;
        mDone(mError);
        Changed;
        Pump;
      end;
    end);
end;

procedure TAtlasLocalHistoryReader.ReadIndex;
var
  mIndex: TAtlasLocalHistoryIndex;
  mBytes: Int64;
  mLastError: string;
begin
  FIndexIsOld := False;
  mBytes := 0;
  Work(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      mIndex := AHistory.Index;
      mBytes := AHistory.SizeBytes;
      mLastError := AHistory.LastError;
    end,
    procedure(AError: string)
    begin
      FIndex := mIndex;
      FView.Phase := TAtlasLocalHistoryPhase.Ready;
      FView.ReadError := AError;
      FView.LastError := mLastError;
      FView.NowUtc := FServices.UtcNow();
      FView.Totals := FServices.Plan.Totals(FIndex, mBytes, FView.NowUtc);
      FFilesAreOld := True;
      ShowEntries;
    end);
end;

procedure TAtlasLocalHistoryReader.ShowEntries;
begin
  FView.Entries := FServices.Plan.Entries(FIndex, FView.Query, FView.Root, CaptionOf());
  if not FChosen or (FView.Entry.Id = 0) then
  begin
    FChosen := False;
    if FView.Entries = nil then
    begin
      Choose(0);
    end
    else
    begin
      Choose(FView.Entries[0].Id);
    end;
  end;
end;

procedure TAtlasLocalHistoryReader.Choose(AEntryId: Integer);
begin
  if AEntryId <> FView.Selected then
  begin
    FView.Selected := AEntryId;
    FView.FilesOf := 0;
    FView.Files := nil;
    FFilesAreOld := True;
  end;
end;

procedure TAtlasLocalHistoryReader.SetQuery(const AQuery: TAtlasLocalHistoryQuery);
begin
  FView.Query := AQuery;
  FView.Message := '';
  if not FClosed and (FView.Phase = TAtlasLocalHistoryPhase.Ready) then
  begin
    ShowEntries;
    Changed;
    Pump;
  end;
end;

procedure TAtlasLocalHistoryReader.Select(AEntryId: Integer);
begin
  FChosen := True;
  FView.Message := '';
  Choose(AEntryId);
  Changed;
  Pump;
end;

procedure TAtlasLocalHistoryReader.SetBusy(AValue: Boolean);
begin
  FView.Busy := AValue;
  Changed;
end;

procedure TAtlasLocalHistoryReader.ShowMessage(const AText: string; AIsBad: Boolean);
begin
  FView.Message := AText;
  FView.MessageIsBad := AIsBad and (AText <> '');
  Changed;
end;

procedure TAtlasLocalHistoryReader.ReadFiles;
var
  mPlan: IAtlasLocalHistoryPlan;
  mIndex: TAtlasLocalHistoryIndex;
  mRoot: string;
  mEntryId: Integer;
  mBuffers: TArray<TAtlasLocalHistoryBuffer>;
  mRows: TArray<TAtlasLocalHistoryFileRow>;
begin
  FFilesAreOld := False;
  mEntryId := FView.Selected;
  if mEntryId = 0 then
  begin
    Exit;
  end;
  // Nur eigene Kopien einfangen: Der Hintergrund liest keine Felder.
  mPlan := FServices.Plan;
  mIndex := FIndex;
  mRoot := FView.Root;
  mBuffers := FServices.Buffers(mRoot, True);
  Work(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      mRows := mPlan.Files(mIndex, mRoot, mEntryId, mBuffers);
    end,
    procedure(AError: string)
    begin
      if mEntryId = FView.Selected then
      begin
        FBuffers := mBuffers;
        FView.Files := mRows;
        FView.FilesOf := mEntryId;
        if AError <> '' then
        begin
          FView.ReadError := AError;
        end;
        FillMeasured;
      end;
    end);
end;

function TAtlasLocalHistoryReader.MeasureFiles: Boolean;
var
  mPlan: IAtlasLocalHistoryPlan;
  mBuffers: TArray<TAtlasLocalHistoryBuffer>;
  mWaiting: TArray<TAtlasLocalHistoryFileRow>;
  mRow: TAtlasLocalHistoryFileRow;
  mCount: Integer;
begin
  mWaiting := nil;
  SetLength(mWaiting, Length(FView.Files));
  mCount := 0;
  for mRow in FView.Files do
  begin
    if mRow.Measure.Difference = TAtlasLocalHistoryDifference.Waiting then
    begin
      mWaiting[mCount] := mRow;
      Inc(mCount);
    end;
  end;
  Result := mCount > 0;
  if not Result then
  begin
    Exit;
  end;
  SetLength(mWaiting, mCount);
  mPlan := FServices.Plan;
  mBuffers := FBuffers;
  mCount := 0;
  Work(
    procedure(AHistory: IAtlasLocalHistory)
    var
      mWatch: TStopwatch;
    begin
      mWatch := TStopwatch.StartNew;
      repeat
        mWaiting[mCount] := mPlan.Measure(AHistory, mWaiting[mCount], mBuffers);
        Inc(mCount);
      until (mCount = Length(mWaiting)) or (mWatch.ElapsedMilliseconds >= cPortionMs);
    end,
    procedure(AError: string)
    begin
      if (AError <> '') and (mCount < Length(mWaiting)) then
      begin
        // Diese Datei nicht noch einmal versuchen.
        mWaiting[mCount].Measure.Difference := TAtlasLocalHistoryDifference.Unreadable;
        mWaiting[mCount].Measure.Error := AError;
        Inc(mCount);
      end;
      TakeMeasured(mWaiting, mCount);
    end);
end;

class function TAtlasLocalHistoryReader.KeyOf(const ARow: TAtlasLocalHistoryFileRow): string;
begin
  // „|“ kommt in keinem Dateinamen vor. Ohne Known bzw. bei Deleted ist der Hash leer.
  Result := string.Join('|', TArray<string>.Create(ARow.FileName, ARow.Version.Hash,
    BoolToStr(ARow.Baseline, True), ARow.NowKey));
end;

procedure TAtlasLocalHistoryReader.TakeMeasured(const ARows: TArray<TAtlasLocalHistoryFileRow>; ACount: Integer);
var
  mAt, mFile: Integer;
begin
  if FMeasured.Count + ACount > cMeasuredMax then
  begin
    FMeasured.Clear;
  end;
  mFile := 0;
  for mAt := 0 to ACount - 1 do
  begin
    FMeasured.AddOrSetValue(KeyOf(ARows[mAt]), ARows[mAt].Measure);
    // Der Inhalt kann seit dem Lesen der Liste neu sein: Die Zeile übernimmt auch sein Kennzeichen.
    while (mFile < Length(FView.Files)) and (FView.Files[mFile].FileName <> ARows[mAt].FileName) do
    begin
      Inc(mFile);
    end;
    if mFile < Length(FView.Files) then
    begin
      FView.Files[mFile] := ARows[mAt];
    end;
  end;
end;

procedure TAtlasLocalHistoryReader.FillMeasured;
var
  mAt: Integer;
  mMeasure: TAtlasLocalHistoryMeasure;
begin
  for mAt := 0 to High(FView.Files) do
  begin
    if FMeasured.TryGetValue(KeyOf(FView.Files[mAt]), mMeasure) then
    begin
      FView.Files[mAt].Measure := mMeasure;
    end;
  end;
end;

end.
