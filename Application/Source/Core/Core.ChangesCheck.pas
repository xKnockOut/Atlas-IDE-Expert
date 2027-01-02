/// <summary>Prüfung der Änderungen vor dem Commit (#2585) in Scheiben: Läufe unter ihrer Kennung, Fehler als
/// Antwort.</summary>
/// <remarks>
/// Host-Rolle Core: beantwortet Anfragen von atlas.server.checkChanges (Lsp.Adapters.ChangesCheck). From = 0 beginnt
/// einen Lauf
/// (Core.ChangesCheck.Run), jede weitere Scheibe führt den mit der Kennung aus der Antwort fort, auch solange er seine
/// Dateien noch ermittelt. Ein Lauf hält Texte und Baseline im Speicher; deshalb bleibt er nur bis zur letzten Scheibe,
/// höchstens cMaxRuns auf einmal (ein zweites Fenster) und bis der Aufrufer ihn mit Release freigibt (abgebrochen,
/// #4346). Läufe, nach denen cIdleMs niemand gefragt hat, räumt die nächste Anfrage weg.
/// Danach heißt die Antwort Expired, und der Aufrufer beginnt von vorn. Was er unterscheidet, steht in
/// TChangesCheckAnswer.Error; nur ein Abbruch kommt als Ausnahme. Der Lauf bleibt dabei erhalten, wenn der Aufrufer
/// seine Kennung schon hat; nach einem Fehler ist er weg.
///
/// Solange Projekte oder Index laden, gibt es keine Antwort (IndexLoading): Regeln, die den Index brauchen, schweigen
/// dann, und die Prüfung meldete weniger als --check. Nicht threadsicher; der Server führt den Befehl in der
/// Reihenfolge der Nachrichten aus.</remarks>
unit Core.ChangesCheck;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Core.ChangesCheck.Run;

type
  TCoreChangesCheck = class
  public const
    /// <summary>So viele Läufe bleiben zugleich.</summary>
    cMaxRuns = 2;
    /// <summary>So lange bleibt ein Lauf ohne Anfrage mindestens.</summary>
    cIdleMs = 10 * 60 * 1000;
  private
    FServices: TChangesCheckServices;
    FTicks: TFunc<UInt64>;
    /// <summary>Offene Läufe, der zuletzt benutzte am Ende.</summary>
    FRuns: TObjectList<TChangesCheckRun>;
    /// <summary>Letzte Anfrage je Lauf in FRuns.</summary>
    FUsed: TList<UInt64>;
    /// <summary>Gibt den Lauf AIndex frei.</summary>
    procedure Drop(AIndex: Integer);
    /// <summary>Gibt Läufe frei, nach denen länger niemand gefragt hat.</summary>
    procedure DropIdle;
    /// <summary>Gibt den Lauf ARun frei; ohne ihn nichts.</summary>
    procedure Release(const ARun: string);
    /// <summary>Platz des Laufs ARun in FRuns, jetzt der zuletzt benutzte; -1, wenn es ihn nicht gibt.</summary>
    function Find(const ARun: string): Integer;
    /// <summary>Beginnt einen Lauf für ARequest; Platz in FRuns.</summary>
    function Start(const ARequest: TChangesCheckRequest): Integer;
    /// <summary>Scheibe zu ARequest aus einem neuen oder dem genannten Lauf.</summary>
    function SliceOf(const ARequest: TChangesCheckRequest; const ACancellation: IJsonRpcCancellationToken):
      TChangesCheckAnswer;
  public
    /// <summary>Prüfung mit den Diensten AServices; ATicks: Millisekunden seit einem festen Zeitpunkt, nil = Uhr des
    /// Rechners.</summary>
    constructor Create(const AServices: TChangesCheckServices; const ATicks: TFunc<UInt64> = nil);
    destructor Destroy; override;
    /// <summary>Beantwortet ARequest, mit Release leer und fertig; ein Abbruch über ACancellation (nil = nie) kommt als
    /// Ausnahme.</summary>
    function Check(const ARequest: TChangesCheckRequest; const ACancellation: IJsonRpcCancellationToken):
      TChangesCheckAnswer;
    /// <summary>Texte der offenen Dokumente ADocuments.</summary>
    class function TextsOf(const ADocuments: IDocumentStore): TArray<TChangesCheckText>; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Files,
  Core.VersionControlChanges;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TChangesCheckMessage = (IndexLoading, Expired);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TChangesCheckMessage] of TAtlasText = (
    (De: 'Projekte oder Symbolindex werden noch geladen'; En: 'Projects or symbol index are still loading'),
    (De: 'Der Prüflauf ist abgelaufen'; En: 'The check run has expired'));

  /// <summary>Fehler der Antwort zum Grund von EVcsChanges.</summary>
  cVcsErrors: array[TVcsFailure] of TChangesCheckError = (TChangesCheckError.Failed, TChangesCheckError.NoWorkingCopy,
    TChangesCheckError.ToolMissing);

/// <summary>Uhr des Rechners in Millisekunden.</summary>
function MachineTicks: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

/// <summary>Antwort mit dem Fehler AError und der Meldung AMessage.</summary>
function FailureOf(AError: TChangesCheckError; const AMessage: string): TChangesCheckAnswer;
begin
  Result := Default(TChangesCheckAnswer);
  Result.Error := AError;
  Result.Message := AMessage;
end;

{ TCoreChangesCheck }

constructor TCoreChangesCheck.Create(const AServices: TChangesCheckServices; const ATicks: TFunc<UInt64>);
begin
  inherited Create;
  FServices := AServices;
  FTicks := ATicks;
  if not Assigned(FTicks) then
  begin
    FTicks := MachineTicks;
  end;
  FRuns := TObjectList<TChangesCheckRun>.Create(True);
  FUsed := TList<UInt64>.Create;
end;

destructor TCoreChangesCheck.Destroy;
begin
  FUsed.Free;
  FRuns.Free;
  inherited Destroy;
end;

procedure TCoreChangesCheck.Drop(AIndex: Integer);
begin
  FRuns.Delete(AIndex);
  FUsed.Delete(AIndex);
end;

procedure TCoreChangesCheck.DropIdle;
var
  mIndex: Integer;
  mNow: UInt64;
begin
  mNow := FTicks();
  for mIndex := FRuns.Count - 1 downto 0 do
  begin
    if mNow - FUsed[mIndex] > cIdleMs then
    begin
      Drop(mIndex);
    end;
  end;
end;

function TCoreChangesCheck.Find(const ARun: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to FRuns.Count - 1 do
  begin
    if FRuns[mIndex].Id = ARun then
    begin
      Result := mIndex;
    end;
  end;
  if Result >= 0 then
  begin
    FRuns.Move(Result, FRuns.Count - 1);
    FUsed.Delete(Result);
    FUsed.Add(FTicks());
    Result := FRuns.Count - 1;
  end;
end;

procedure TCoreChangesCheck.Release(const ARun: string);
var
  mSlot: Integer;
begin
  mSlot := Find(ARun);
  if mSlot >= 0 then
  begin
    Drop(mSlot);
  end;
end;

function TCoreChangesCheck.Start(const ARequest: TChangesCheckRequest): Integer;
begin
  Release(ARequest.Run);
  while FRuns.Count >= cMaxRuns do
  begin
    Drop(0);
  end;
  Result := FRuns.Add(TChangesCheckRun.Create(FServices, ARequest));
  FUsed.Add(FTicks());
end;

function TCoreChangesCheck.SliceOf(const ARequest: TChangesCheckRequest;
  const ACancellation: IJsonRpcCancellationToken): TChangesCheckAnswer;
var
  mSlot: Integer;
begin
  if ARequest.From > 0 then
  begin
    mSlot := Find(ARequest.Run);
  end
  else
  begin
    mSlot := Start(ARequest);
  end;
  if mSlot < 0 then
  begin
    Exit(FailureOf(TChangesCheckError.Expired, cTexts[TChangesCheckMessage.Expired].Text));
  end;
  try
    Result := FRuns[mSlot].Slice(ARequest.From, ARequest.BudgetMs, ACancellation);
  except
    on E: Exception do
    begin
      // Nach einem Abbruch geht der Lauf weiter, wenn der Aufrufer seine Kennung schon hat.
      if (ARequest.From = 0) or not (E is EJsonRpcError) then
      begin
        Drop(mSlot);
      end;
      raise;
    end;
  end;
  if Result.Done then
  begin
    Drop(mSlot);
  end;
end;

function TCoreChangesCheck.Check(const ARequest: TChangesCheckRequest;
  const ACancellation: IJsonRpcCancellationToken): TChangesCheckAnswer;
begin
  DropIdle;
  if ARequest.Release then
  begin
    Release(ARequest.Run);
    Result := Default(TChangesCheckAnswer);
    Result.Run := ARequest.Run;
    Result.Done := True;
    Exit;
  end;
  if FServices.IndexPending() then
  begin
    Exit(FailureOf(TChangesCheckError.IndexLoading, cTexts[TChangesCheckMessage.IndexLoading].Text));
  end;
  try
    Result := SliceOf(ARequest, ACancellation);
  except
    on E: EVcsChanges do
    begin
      Result := FailureOf(cVcsErrors[E.Reason], E.Message);
    end;
    on E: Exception do
    begin
      // Einstellungen oder Baseline nicht lesbar; Abbruch und Programmfehler gehen weiter.
      if not (TTextFiles.IsFileError(E) or (E is EFileEncodingError) or (E is ERuleBaseline)) then
      begin
        raise;
      end;
      Result := FailureOf(TChangesCheckError.Failed, E.Message);
    end;
  end;
end;

class function TCoreChangesCheck.TextsOf(const ADocuments: IDocumentStore): TArray<TChangesCheckText>;
var
  mDocuments: TArray<ITextDocument>;
  mIndex: Integer;
begin
  mDocuments := ADocuments.Documents;
  Result := nil;
  SetLength(Result, Length(mDocuments));
  for mIndex := 0 to High(mDocuments) do
  begin
    Result[mIndex].FileName := TDocumentUris.ToPath(mDocuments[mIndex].Uri);
    Result[mIndex].Text := mDocuments[mIndex].Text;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.ChangesCheck', cTexts);

end.
