/// <summary>Anker aller Haltepunkte einer Sitzung mit Ablage und Durchlauf je Datei, ohne IDE.</summary>
/// <remarks>
/// Haltepunkte wandern mit dem Code (#841), Bestand und Durchlauf:
/// - Anker der Haltepunkte dieser Sitzung und gespeicherte Anker früherer Sitzungen, zu denen es (noch) keinen
///   Haltepunkt gab; beide stehen in breakpoint-anchors.json im übergebenen Ordner. Ein gespeicherter Anker wird beim
///   ersten Haltepunkt an seiner Zeile immer nachgezogen (Änderung bei geschlossener IDE).
/// - Durchlauf: BeginPass, je Datei FollowFile bzw. KeepFile, FinishPass. Bis FinishPass gelten die bisherigen Anker.
/// - Eine Datei wird nur bearbeitet, wenn sich ihr Text geändert hat oder ein Haltepunkt noch keinen Anker hat.
///   Verschoben und verwaist gemeldet wird nur bei einer Änderung von außen (TAtlasBreakpointAnchors.IsExternal) oder
///   für einen gespeicherten Anker; sonst nimmt die IDE ihre Haltepunkte selbst mit, und der Anker wird neu genommen.
/// - Haltepunkte, die die IDE mitgenommen hat, nennt Carried: Was an der Zeile hängt, muss nachziehen (#4570).
/// Haltepunkte und Texte liest Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchors. Zeilen ab 0. Nicht threadsicher:
/// nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorStore;

interface

uses
  System.Generics.Collections,
  Atlas.Text.Anchors.Method,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow;

type
  /// <summary>Setzt IAtlasBreakpointAnchorStore um.</summary>
  TAtlasBreakpointAnchorStore = class(TInterfacedObject, IAtlasBreakpointAnchorStore)
  public const
    cFileName = 'breakpoint-anchors.json';
  private
    FFolder: string;
    /// <summary>Anker der Haltepunkte dieser Sitzung, Schlüssel TAtlasBreakpointAnchors.Key.</summary>
    FAnchors: TDictionary<string, TAtlasAnchoredBreakpoint>;
    /// <summary>Gespeicherte Anker, zu denen es in dieser Sitzung (noch) keinen Haltepunkt gab.</summary>
    FStored: TDictionary<string, TAtlasAnchoredBreakpoint>;
    /// <summary>Zuletzt gesehener Stand je Datei.</summary>
    FFiles: TDictionary<string, TAtlasAnchorFileSeen>;
    /// <summary>Anker des laufenden Durchlaufs.</summary>
    FNext: TDictionary<string, TAtlasAnchoredBreakpoint>;
    FMoves: TAtlasAnchorMoves;
    FOrphans: TAtlasAnchorOrphans;
    /// <summary>Von der IDE mitgenommene Haltepunkte des laufenden und des zuletzt beendeten Durchlaufs.</summary>
    FCarried, FLastCarried: TAtlasAnchorMoves;
    FDirty: Boolean;
    /// <summary>Datei der Ablage.</summary>
    function StateFile: string;
    /// <summary>Verankerter Haltepunkt an ALine aus dem zerlegten Text AText.</summary>
    class function Capture(const AText: TAtlasMethodAnchorText; const AFileName: string;
      ALine: Integer): TAtlasAnchoredBreakpoint; static;
    /// <summary>Ist für die Datei etwas zu tun: Text geändert (AChanged) oder ein Haltepunkt ohne Anker?</summary>
    function NeedsWork(const AFileName: string; const ALines: TArray<Integer>; AChanged: Boolean): Boolean;
    /// <summary>Haltepunkte der Datei AFileName, die die IDE in den Text AText mitgenommen hat; ALines: Zeilen der
    /// Haltepunkte jetzt.</summary>
    function CarriedIn(const AText: TAtlasMethodAnchorText; const AFileName: string;
      const ALines: TArray<Integer>): TAtlasAnchorMoves;
    /// <summary>Zieht den Haltepunkt in Zeile ALine der Datei AFileName mit dem Text AText nach oder legt seinen Anker
    /// an.</summary>
    procedure FollowLine(const AText: TAtlasMethodAnchorText; const AFileName: string; ALine: Integer;
      AChanged, AExternal: Boolean);
  public
    /// <summary>Ohne Anker; die Ablage liegt in AFolder.</summary>
    constructor Create(const AFolder: string);
    /// <summary>Gibt die Tabellen frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Load;
    /// <inheritdoc/>
    function Save(out AError: string): Boolean;
    /// <inheritdoc/>
    function Dirty: Boolean;
    /// <inheritdoc/>
    procedure BeginPass;
    /// <inheritdoc/>
    procedure KeepFile(const AFileName: string; const ALines: TArray<Integer>);
    /// <inheritdoc/>
    procedure FollowFile(const AFileName: string; const ALines: TArray<Integer>; const ASource: string;
      AChangedOn: TDateTime);
    /// <inheritdoc/>
    procedure FinishPass(out AMoves: TAtlasAnchorMoves; out AOrphans: TAtlasAnchorOrphans);
    /// <inheritdoc/>
    function Carried: TAtlasAnchorMoves;
    /// <inheritdoc/>
    procedure Forget(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure Anchor(const AFileName: string; ALine: Integer; const ASource: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors;

{ TAtlasBreakpointAnchorStore }

constructor TAtlasBreakpointAnchorStore.Create(const AFolder: string);
begin
  inherited Create;
  FFolder := AFolder;
  FAnchors := TDictionary<string, TAtlasAnchoredBreakpoint>.Create;
  FStored := TDictionary<string, TAtlasAnchoredBreakpoint>.Create;
  FFiles := TDictionary<string, TAtlasAnchorFileSeen>.Create;
  FNext := TDictionary<string, TAtlasAnchoredBreakpoint>.Create;
end;

destructor TAtlasBreakpointAnchorStore.Destroy;
begin
  FreeAndNil(FNext);
  FreeAndNil(FFiles);
  FreeAndNil(FStored);
  FreeAndNil(FAnchors);
  inherited Destroy;
end;

function TAtlasBreakpointAnchorStore.StateFile: string;
begin
  Result := TPath.Combine(FFolder, cFileName);
end;

procedure TAtlasBreakpointAnchorStore.Load;
var
  mText: string;
  mItems: TAtlasAnchoredBreakpoints;
  mItem: TAtlasAnchoredBreakpoint;
begin
  if not (TAtlasDataFile.TryRead(StateFile, mText) and TAtlasBreakpointAnchors.Parse(mText, mItems)) then
  begin
    Exit;
  end;
  for mItem in mItems do
  begin
    // Anker gelöschter Dateien fallen weg.
    if TFile.Exists(mItem.FileName) then
    begin
      FStored.AddOrSetValue(TAtlasBreakpointAnchors.Key(mItem.FileName, mItem.Line), mItem);
    end;
  end;
end;

function TAtlasBreakpointAnchorStore.Save(out AError: string): Boolean;
begin
  AError := '';
  FDirty := False;
  Result := False;
  try
    TAtlasDataFile.Write(StateFile,
      TAtlasBreakpointAnchors.ToJson(FAnchors.Values.ToArray + FStored.Values.ToArray));
    Result := True;
  except
    // Ohne Datei geht nur das Nachziehen nach einem Neustart verloren.
    on E: Exception do
      AError := E.Message;
  end;
end;

function TAtlasBreakpointAnchorStore.Dirty: Boolean;
begin
  Result := FDirty;
end;

procedure TAtlasBreakpointAnchorStore.BeginPass;
begin
  FNext.Clear;
  FMoves := nil;
  FOrphans := nil;
  FCarried := nil;
end;

procedure TAtlasBreakpointAnchorStore.KeepFile(const AFileName: string; const ALines: TArray<Integer>);
var
  mLine: Integer;
  mKey: string;
  mItem: TAtlasAnchoredBreakpoint;
begin
  for mLine in ALines do
  begin
    mKey := TAtlasBreakpointAnchors.Key(AFileName, mLine);
    if FAnchors.TryGetValue(mKey, mItem) then
    begin
      FNext.AddOrSetValue(mKey, mItem);
    end;
  end;
end;

class function TAtlasBreakpointAnchorStore.Capture(const AText: TAtlasMethodAnchorText; const AFileName: string;
  ALine: Integer): TAtlasAnchoredBreakpoint;
begin
  Result := TAtlasAnchoredBreakpoint.Create(AFileName, ALine, TAtlasMethodAnchors.Capture(AText, ALine));
end;

function TAtlasBreakpointAnchorStore.NeedsWork(const AFileName: string; const ALines: TArray<Integer>;
  AChanged: Boolean): Boolean;
var
  mLine: Integer;
begin
  Result := AChanged;
  for mLine in ALines do
  begin
    Result := Result or not FAnchors.ContainsKey(TAtlasBreakpointAnchors.Key(AFileName, mLine));
  end;
end;

function TAtlasBreakpointAnchorStore.CarriedIn(const AText: TAtlasMethodAnchorText; const AFileName: string;
  const ALines: TArray<Integer>): TAtlasAnchorMoves;
var
  mItem: TAtlasAnchoredBreakpoint;
  mResult: TAtlasAnchorResult;
  mMoves: TAtlasAnchorMoves;
begin
  mMoves := nil;
  for mItem in FAnchors.Values do
  begin
    if TPathKeys.Same(mItem.FileName, AFileName) then
    begin
      mResult := TAtlasBreakpointAnchors.Follow(AText, mItem);
      if mResult.Step = TAtlasAnchorStep.Move then
      begin
        mMoves := mMoves + [TAtlasAnchorMove.Create(AFileName, mItem.Line, mResult.Line)];
      end;
    end;
  end;
  // Feste Reihenfolge, nicht die der Tabelle.
  Result := TAtlasBreakpointAnchorFlow.CarriedOf(TAtlasBreakpointAnchors.Ordered(mMoves), ALines);
end;

procedure TAtlasBreakpointAnchorStore.FollowFile(const AFileName: string; const ALines: TArray<Integer>;
  const ASource: string; AChangedOn: TDateTime);
var
  mText: TAtlasMethodAnchorText;
  mSeen, mNow: TAtlasAnchorFileSeen;
  mKnown, mChanged, mExternal: Boolean;
  mLine: Integer;
  mCarried: TAtlasAnchorMoves;
begin
  mNow := Default(TAtlasAnchorFileSeen);
  mNow.Hash := THashBobJenkins.GetHashValue(ASource);
  mNow.Age := AChangedOn;
  mKnown := FFiles.TryGetValue(TPathKeys.KeyOf(AFileName), mSeen);
  mChanged := TAtlasBreakpointAnchorFlow.Changed(mKnown, mSeen, mNow.Hash);
  if not NeedsWork(AFileName, ALines, mChanged) then
  begin
    KeepFile(AFileName, ALines);
    Exit;
  end;
  mText := TAtlasMethodAnchorText.Create(ASource);
  mNow.LineCount := Length(mText.Lines);
  mExternal := TAtlasBreakpointAnchors.IsExternal(mKnown, mKnown and (mSeen.Age <> mNow.Age), mSeen.LineCount,
    mNow.LineCount);
  mCarried := nil;
  if mChanged then
  begin
    mCarried := CarriedIn(mText, AFileName, ALines);
    FCarried := FCarried + mCarried;
  end;
  for mLine in ALines do
  begin
    if TAtlasBreakpointAnchorFlow.HasTarget(mCarried, mLine) then
    begin
      // Schon da, wo er hingehört; der alte Anker dieser Zeile gehörte einem anderen Haltepunkt.
      FNext.AddOrSetValue(TAtlasBreakpointAnchors.Key(AFileName, mLine), Capture(mText, AFileName, mLine));
    end
    else
    begin
      FollowLine(mText, AFileName, mLine, mChanged, mExternal);
    end;
  end;
  FFiles.AddOrSetValue(TPathKeys.KeyOf(AFileName), mNow);
  FDirty := True;
end;

procedure TAtlasBreakpointAnchorStore.FollowLine(const AText: TAtlasMethodAnchorText; const AFileName: string;
  ALine: Integer; AChanged, AExternal: Boolean);
var
  mKey: string;
  mItem: TAtlasAnchoredBreakpoint;
  mHasAnchor, mHasStored: Boolean;
  mCase: TAtlasAnchorCase;
  mResult: TAtlasAnchorResult;
  mOrphan: TAtlasAnchorOrphan;
begin
  mKey := TAtlasBreakpointAnchors.Key(AFileName, ALine);
  mHasAnchor := FAnchors.TryGetValue(mKey, mItem);
  mHasStored := not mHasAnchor and FStored.TryGetValue(mKey, mItem);
  mCase := TAtlasBreakpointAnchorFlow.CaseOf(mHasAnchor, mHasStored, AChanged);
  if mCase = TAtlasAnchorCase.Added then
  begin
    // Neuer Haltepunkt: Anker merken.
    FNext.AddOrSetValue(mKey, Capture(AText, AFileName, ALine));
    Exit;
  end;
  if mCase = TAtlasAnchorCase.Unchanged then
  begin
    // Datei unverändert: Anker bleibt (auch der alte eines verwaisten Haltepunkts).
    FNext.AddOrSetValue(mKey, mItem);
    Exit;
  end;
  if mCase = TAtlasAnchorCase.Stored then
  begin
    // Gespeicherter Anker aus einer früheren Sitzung: immer nachziehen.
    FStored.Remove(mKey);
  end;
  mItem.Line := ALine;
  mResult := TAtlasBreakpointAnchors.Follow(AText, mItem);
  case TAtlasBreakpointAnchorFlow.OutcomeOf(mResult.Step, AExternal, mCase = TAtlasAnchorCase.Stored) of
    TAtlasAnchorOutcome.Recapture:
      FNext.AddOrSetValue(mKey, Capture(AText, AFileName, ALine));
    TAtlasAnchorOutcome.Move:
      begin
        FMoves := FMoves + [TAtlasAnchorMove.Create(AFileName, ALine, mResult.Line)];
        FNext.AddOrSetValue(TAtlasBreakpointAnchors.Key(AFileName, mResult.Line),
          Capture(AText, AFileName, mResult.Line));
      end;
    TAtlasAnchorOutcome.Orphan:
      begin
        // Verwaist: alter Anker bleibt, damit ein späterer Stand ihn wiederfinden kann.
        mOrphan.Item := mItem;
        mOrphan.Suggestion := mResult.Line;
        FOrphans := FOrphans + [mOrphan];
        FNext.AddOrSetValue(mKey, mItem);
      end;
  end;
end;

procedure TAtlasBreakpointAnchorStore.FinishPass(out AMoves: TAtlasAnchorMoves; out AOrphans: TAtlasAnchorOrphans);
var
  mOld: TDictionary<string, TAtlasAnchoredBreakpoint>;
begin
  mOld := FAnchors;
  FAnchors := FNext;
  FNext := mOld;
  AMoves := FMoves;
  AOrphans := FOrphans;
  FLastCarried := FCarried;
  BeginPass;
end;

function TAtlasBreakpointAnchorStore.Carried: TAtlasAnchorMoves;
begin
  Result := FLastCarried;
end;

procedure TAtlasBreakpointAnchorStore.Forget(const AFileName: string; ALine: Integer);
begin
  FAnchors.Remove(TAtlasBreakpointAnchors.Key(AFileName, ALine));
  FDirty := True;
end;

procedure TAtlasBreakpointAnchorStore.Anchor(const AFileName: string; ALine: Integer; const ASource: string);
begin
  FAnchors.AddOrSetValue(TAtlasBreakpointAnchors.Key(AFileName, ALine),
    Capture(TAtlasMethodAnchorText.Create(ASource), AFileName, ALine));
  FDirty := True;
end;

end.
