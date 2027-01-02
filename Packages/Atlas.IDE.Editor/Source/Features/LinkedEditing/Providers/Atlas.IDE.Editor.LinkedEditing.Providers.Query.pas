/// <summary>Anfrage für „Bezeichner live mitziehen“: fragt den Server, wenn der Cursor auf einem Bezeichner
/// ruht.</summary>
/// <remarks>
/// Ruht der Cursor auf einem Bezeichner (cIdleTicks Takte ohne Bewegung), fragt Atlas im Hintergrund den Server nach
/// den Vorkommen (linkedEditingRange mit "atlasLocals", #658). Die Antwort kommt über TAtlasMainThread im Hauptthread
/// zurück; nur die jüngste zählt und gilt für den Text, mit dem gefragt wurde. Laufende Anfragen halten die Sitzung
/// als rohen Zeiger: Shutdown wartet sie ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.LinkedEditing.Providers.Query;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Editor.LinkedEditing.Contract;

type
  /// <summary>Fragt den Server nach den Vorkommen am ruhenden Cursor und hält die letzte Antwort.</summary>
  TAtlasLinkedEditingQuery = class(TInterfacedObject, IAtlasLinkedEditingQuery)
  private const
    /// <summary>So viele Takte ohne Bewegung, bevor Atlas den Server fragt.</summary>
    cIdleTicks = 2;
  private type
    /// <summary>Hält eingereihte Antworten davon ab, eine beendete Anfrage zu benutzen.</summary>
    TAliveFlag = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private
    FSession: TAtlasSessionFunc;
    FWorkers: TAtlasWorkerSlot;
    FFlag: TAliveFlag;
    FFlagRef: IInterface;
    FRequest: Integer;
    FIdleKey: string;
    FIdleCount: Integer;
    FAskedKey: string;
    FCandidate: TAtlasLinkedCandidate;
    /// <summary>Deckt die letzte Antwort die Stelle noch ab?</summary>
    function Covers(const AFileName: string; ALine, ACharacter: Integer): Boolean;
    /// <summary>Fragt den Server im Hintergrund nach den Vorkommen an der Stelle ALine, ACharacter.</summary>
    procedure Ask(const ASurface: IAtlasEditSurface; ALine, ACharacter: Integer);
    /// <summary>Arbeiter starten, der ASession fragt und ACandidate mit der Antwort in den Hauptthread gibt.</summary>
    procedure StartWorker(ASession: TLspSession; const ACandidate: TAtlasLinkedCandidate;
      ALine, ACharacter: Integer);
    /// <summary>Antwort übernehmen, wenn sie zur jüngsten Anfrage gehört.</summary>
    procedure Accept(ARequest: Integer; const ACandidate: TAtlasLinkedCandidate);
  public
    /// <summary>ASession: laufende Sitzung oder nil.</summary>
    constructor Create(const ASession: TAtlasSessionFunc);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Watch(const ASurface: IAtlasEditSurface);
    /// <inheritdoc/>
    function Candidate: TAtlasLinkedCandidate;
    /// <inheritdoc/>
    procedure Prune;
    /// <inheritdoc/>
    procedure Drop;
    /// <inheritdoc/>
    procedure Forget;
    /// <inheritdoc/>
    procedure Shutdown;
    /// <summary>Neue Anfrage als Vertrag; ASession: laufende Sitzung oder nil.</summary>
    class function New(const ASession: TAtlasSessionFunc): IAtlasLinkedEditingQuery; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Atlas.Text.Chars,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Editor.LinkedEditing.Internals.Ranges;

/// <summary>Steht an oder vor ACharacter ein Zeichen eines Bezeichners?</summary>
function NearIdentifier(const ALine: string; ACharacter: Integer): Boolean;
begin
  Result := ((ACharacter < Length(ALine)) and TTextChars.IsIdentChar(ALine[ACharacter + 1])) or
    ((ACharacter > 0) and (ACharacter <= Length(ALine)) and TTextChars.IsIdentChar(ALine[ACharacter]));
end;

/// <summary>Fragt ASession nach den Vorkommen an der Stelle und trägt sie in ACandidate ein; ohne Antwort bleibt es
/// ungültig.</summary>
procedure Fetch(ASession: TLspSession; const AUse: ILspSessionUse; ALine, ACharacter: Integer;
  var ACandidate: TAtlasLinkedCandidate);
var
  mAnswer: TJSONValue;
begin
  try
    AUse.Enter;
    try
      mAnswer := ASession.LinkedLocals(ACandidate.FileName, ALine, ACharacter);
    finally
      AUse.Leave;
    end;
    try
      TAtlasLinkedEditing.FromJson(mAnswer, ACandidate.Ranges, ACandidate.Conflicts);
    finally
      mAnswer.Free;
    end;
  except
    // Server langsam oder weg: keine Sitzung, die Taste geht an die IDE.
    on ELspClientError do
    begin
      ACandidate.Ranges := nil;
    end;
  end;
  ACandidate.Valid := Length(ACandidate.Ranges) > 0;
end;

{ TAtlasLinkedEditingQuery }

class function TAtlasLinkedEditingQuery.New(const ASession: TAtlasSessionFunc): IAtlasLinkedEditingQuery;
begin
  Result := TAtlasLinkedEditingQuery.Create(ASession);
end;

constructor TAtlasLinkedEditingQuery.Create(const ASession: TAtlasSessionFunc);
begin
  inherited Create;
  FSession := ASession;
  FFlag := TAliveFlag.Create;
  FFlag.Alive := True;
  FFlagRef := FFlag;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasLinkedEditingQuery.Destroy;
begin
  if FWorkers <> nil then
  begin
    Shutdown;
  end;
  FreeAndNil(FWorkers);
  FFlagRef := nil;
  FCandidate := Default(TAtlasLinkedCandidate);
  inherited Destroy;
end;

procedure TAtlasLinkedEditingQuery.Shutdown;
begin
  // Laufende Anfragen halten die Sitzung als rohen Zeiger: bis zu ihrem Ende abwarten (sie haben eine eigene
  // Zeitgrenze), nicht nur bis cStopMs.
  FWorkers.Stop(TAtlasWorkerSlot.cWaitForever);
  FFlag.Alive := False;
end;

function TAtlasLinkedEditingQuery.Candidate: TAtlasLinkedCandidate;
begin
  Result := FCandidate;
end;

function TAtlasLinkedEditingQuery.Covers(const AFileName: string; ALine, ACharacter: Integer): Boolean;
begin
  Result := FCandidate.Valid and TPathKeys.Same(FCandidate.FileName, AFileName) and
    (TAtlasLinkedEditing.IndexAt(FCandidate.Ranges, ALine, ACharacter) >= 0);
end;

procedure TAtlasLinkedEditingQuery.Ask(const ASurface: IAtlasEditSurface; ALine, ACharacter: Integer);
var
  mSession: TLspSession;
  mCandidate: TAtlasLinkedCandidate;
begin
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mCandidate := Default(TAtlasLinkedCandidate);
  mCandidate.FileName := ASurface.FileName;
  mCandidate.Text := ASurface.Text;
  mSession.Sync(mCandidate.FileName, mCandidate.Text);
  FWorkers.Prune;
  Inc(FRequest);
  StartWorker(mSession, mCandidate, ALine, ACharacter);
end;

procedure TAtlasLinkedEditingQuery.StartWorker(ASession: TLspSession; const ACandidate: TAtlasLinkedCandidate;
  ALine, ACharacter: Integer);
var
  mOwner: TAtlasLinkedEditingQuery;
  mFlag: TAliveFlag;
  mFlagRef: IInterface;
  mRequest: Integer;
  mAsked: TAtlasLinkedCandidate;
  mUse: ILspSessionUse;
begin
  mOwner := Self;
  mFlag := FFlag;
  mFlagRef := FFlagRef;
  mRequest := FRequest;
  mAsked := ACandidate;
  mUse := ASession.Use;
  FWorkers.Start(TThread.CreateAnonymousThread(
    procedure
    var
      mAnswer: TAtlasLinkedCandidate;
    begin
      mAnswer := mAsked;
      Fetch(ASession, mUse, ALine, ACharacter, mAnswer);
      // Atlas gehört der Eintrag: beim Entladen verworfen.
      TAtlasMainThread.Queue(TAtlasFeature.LinkedEditing,
        procedure
        begin
          TAtlasGuard.Run(TAtlasFeature.LinkedEditing,
            procedure
            begin
              // Nach dem Beenden verworfen; mFlagRef hält den Merker.
              if (mFlagRef <> nil) and mFlag.Alive then
              begin
                mOwner.Accept(mRequest, mAnswer);
              end;
            end);
        end);
    end));
end;

procedure TAtlasLinkedEditingQuery.Watch(const ASurface: IAtlasEditSurface);
var
  mLine, mCharacter: Integer;
  mFileName, mLineText, mKey: string;
begin
  if (ASurface = nil) or ASurface.IsReadOnly then
  begin
    Exit;
  end;
  ASurface.ReadCaret(mLine, mCharacter);
  mFileName := ASurface.FileName;
  mLineText := ASurface.LineText(mLine);
  mKey := Format('%s|%d|%d|', [mFileName, mLine, mCharacter]) + mLineText;
  if mKey <> FIdleKey then
  begin
    FIdleKey := mKey;
    FIdleCount := 0;
    Exit;
  end;
  Inc(FIdleCount);
  // Die letzte Antwort deckt den Cursor noch ab; jede Änderung am Text verwirft sie (Forget).
  if (FIdleCount = cIdleTicks) and (mKey <> FAskedKey) and NearIdentifier(mLineText, mCharacter) and
    not Covers(mFileName, mLine, mCharacter) then
  begin
    FAskedKey := mKey;
    FCandidate.Valid := False;
    Ask(ASurface, mLine, mCharacter);
  end;
end;

procedure TAtlasLinkedEditingQuery.Accept(ARequest: Integer; const ACandidate: TAtlasLinkedCandidate);
begin
  // Nur die jüngste Antwort zählt.
  if ARequest = FRequest then
  begin
    FCandidate := ACandidate;
  end;
end;

procedure TAtlasLinkedEditingQuery.Prune;
begin
  FWorkers.Prune;
end;

procedure TAtlasLinkedEditingQuery.Drop;
begin
  FCandidate.Valid := False;
end;

procedure TAtlasLinkedEditingQuery.Forget;
begin
  FCandidate.Valid := False;
  FAskedKey := '';
end;

end.
