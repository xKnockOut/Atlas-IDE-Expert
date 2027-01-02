/// <summary>Stand des Dialogs „Befehl auf mehrere Issues“ (#3804), ohne Fenster.</summary>
/// <remarks>
/// Entscheidet, was der Dialog zeigt und was gesperrt ist:
/// - Anwenden geht nur mit genau dem Text, den der Tracker zuletzt geprüft hat.
/// - Ein Lauf nimmt die ersten cAtlasBulkMaxIssues Issues, die noch nicht
///   geändert sind; der nächste Lauf nimmt den Rest und das Abgelehnte.
/// - Ergebnisse gelten über alle Läufe des Dialogs. Was ein Lauf nicht begonnen
///   hat, behält sein früheres Ergebnis.
/// - Alles, was nicht geändert ist, bleibt danach ausgewählt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Plan;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog;

type
  /// <summary>Stand des Dialogs: Auswahl, letzte Prüfung, Lauf und Ergebnisse.</summary>
  TAtlasBulkDialogPlan = class
  public const
    /// <summary>So viele Kennungen nennt die Rückfrage beim Namen.</summary>
    cNamedKeys = 5;
  private type
    /// <summary>Was der Dialog gerade tut.</summary>
    TPhase = (phReady, phRunning, phHalting);
  private
    /// <summary>Auswahl, für die der Dialog offen ist.</summary>
    FRequest: TAtlasBulkRequest;
    /// <summary>Ergebnis je Issue der Auswahl.</summary>
    FItems: TArray<TAtlasBulkItem>;
    /// <summary>Letzte Prüfung.</summary>
    FCheck: TAtlasCommandCheck;
    /// <summary>Was der Dialog gerade tut.</summary>
    FPhase: TPhase;
    /// <summary>Stellen der Issues des Laufs in FItems.</summary>
    FRows: TArray<Integer>;
    /// <summary>So viele Issues hat der Lauf hinter sich.</summary>
    FSteps: Integer;
    /// <summary>Mindestens ein Lauf ist zu Ende.</summary>
    FRan: Boolean;
    /// <summary>Stellen der Issues, die der nächste Lauf nimmt.</summary>
    function PendingRows: TArray<Integer>;
    /// <summary>Anzahl der Issues mit AOutcome.</summary>
    function CountOf(AOutcome: TAtlasBulkOutcome): Integer;
    /// <summary>Kennungen der Rückfrage: die ersten cNamedKeys und die Zahl der übrigen.</summary>
    function NamedKeys: string;
    /// <summary>Satz, was ausgewählt bleibt; '' wenn nichts.</summary>
    function KeepsText: string;
    /// <summary>Wert von Running.</summary>
    function GetRunning: Boolean;
    /// <summary>Wert von Halting.</summary>
    function GetHalting: Boolean;
    /// <summary>Wert von Total.</summary>
    function GetTotal: Integer;
  public
    /// <summary>Stand zu ARequest: nichts geprüft, nichts begonnen.</summary>
    constructor Create(const ARequest: TAtlasBulkRequest);
    /// <summary>Übernimmt das Ergebnis einer Prüfung.</summary>
    procedure TakeCheck(const ACheck: TAtlasCommandCheck);
    /// <summary>Kennungen, die der nächste Lauf nimmt.</summary>
    function Keys: TArray<string>;
    /// <summary>Kennungen, die ausgewählt bleiben: alle, die nicht geändert sind.</summary>
    function Remaining: TArray<string>;
    /// <summary>Gibt es noch Issues für einen Lauf?</summary>
    function HasPending: Boolean;
    /// <summary>Darf ACommand jetzt angewendet werden?</summary>
    function CanApply(const ACommand: string): Boolean;
    /// <summary>Beginnt einen Lauf und liefert seine Kennungen.</summary>
    function Start: TArray<string>;
    /// <summary>Ergebnis des Issues an der Stelle AIndex des Laufs; liefert seine Zeile, -1 außerhalb.</summary>
    function TakeStep(AIndex: Integer; const AItem: TAtlasBulkItem): Integer;
    /// <summary>Beendet den Lauf mit seinen Ergebnissen.</summary>
    procedure Finish(const AItems: TArray<TAtlasBulkItem>);
    /// <summary>Der Benutzer hält den Lauf an.</summary>
    procedure Halt;
    /// <summary>Kopfzeile: Anzahl und Abfrage bzw. Hinweis auf die Obergrenze.</summary>
    function HeadText: string;
    /// <summary>Zeile unter dem Feld zu ACommand: Wirkung, Grund der Ablehnung oder „wird geprüft“.</summary>
    function StatusText(const ACommand: string): string;
    /// <summary>Ist der Text dieser Zeile ein Fehler?</summary>
    function IsProblem(const ACommand: string): Boolean;
    /// <summary>Aufschrift von „Auf N Issues anwenden …“.</summary>
    function ApplyCaption: string;
    /// <summary>Aufschrift des zweiten Knopfs: Abbrechen, Anhalten, Hält an, Schließen.</summary>
    function CloseCaption: string;
    /// <summary>Fortschritt, z. B. „5 von 12“.</summary>
    function ProgressText: string;
    /// <summary>Ergebnis nach dem Lauf in einem Satz; '' vorher und währenddessen.</summary>
    function SummaryText: string;
    /// <summary>Ergebnis der Zeile ARow mit dem Grund AReason; '' ohne Ergebnis.</summary>
    function ResultText(ARow: Integer; const AReason: string): string;
    /// <summary>Rückfrage vor dem Anwenden von ACommand.</summary>
    function Question(const ACommand: string): string;
    /// <summary>Letzte Prüfung.</summary>
    property Check: TAtlasCommandCheck read FCheck;
    /// <summary>Auswahl, für die der Dialog offen ist.</summary>
    property Request: TAtlasBulkRequest read FRequest;
    /// <summary>Ergebnis je Issue der Auswahl, in ihrer Reihenfolge.</summary>
    property Items: TArray<TAtlasBulkItem> read FItems;
    /// <summary>Läuft gerade ein Befehl?</summary>
    property Running: Boolean read GetRunning;
    /// <summary>Hält der Lauf nach dem jetzigen Issue an?</summary>
    property Halting: Boolean read GetHalting;
    /// <summary>So viele Issues hat der Lauf hinter sich.</summary>
    property Steps: Integer read FSteps;
    /// <summary>So viele Issues nimmt der Lauf.</summary>
    property Total: Integer read GetTotal;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Texts;

const
  /// <summary>Trennt Wirkungen, Kennungen und Zahlen.</summary>
  cSeparator = ', ';

/// <summary>Anzahl der Issues in AItems, für die der Befehl noch aussteht.</summary>
function NotDone(const AItems: TArray<TAtlasBulkItem>): Integer;
var
  mItem: TAtlasBulkItem;
begin
  Result := 0;
  for mItem in AItems do
  begin
    Inc(Result, Ord(not mItem.Done));
  end;
end;

/// <summary>Kennungen von AItems an den Stellen ARows.</summary>
function KeysAt(const AItems: TArray<TAtlasBulkItem>; const ARows: TArray<Integer>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    Result[mIndex] := AItems[ARows[mIndex]].Key;
  end;
end;

{ TAtlasBulkDialogPlan }

constructor TAtlasBulkDialogPlan.Create(const ARequest: TAtlasBulkRequest);
var
  mIndex: Integer;
begin
  inherited Create;
  FRequest := ARequest;
  FCheck := TAtlasCommandCheck.None('', 0);
  SetLength(FItems, Length(ARequest.Issues));
  for mIndex := 0 to High(FItems) do
  begin
    FItems[mIndex] := TAtlasBulkItem.Create(ARequest.Issues[mIndex].Key);
  end;
end;

procedure TAtlasBulkDialogPlan.TakeCheck(const ACheck: TAtlasCommandCheck);
begin
  FCheck := ACheck;
end;

function TAtlasBulkDialogPlan.PendingRows: TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FItems));
  mCount := 0;
  for mIndex := 0 to High(FItems) do
  begin
    if not FItems[mIndex].Done and (mCount < cAtlasBulkMaxIssues) then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasBulkDialogPlan.CountOf(AOutcome: TAtlasBulkOutcome): Integer;
var
  mItem: TAtlasBulkItem;
begin
  Result := 0;
  for mItem in FItems do
  begin
    if mItem.Outcome = AOutcome then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasBulkDialogPlan.Keys: TArray<string>;
begin
  Result := KeysAt(FItems, PendingRows);
end;

function TAtlasBulkDialogPlan.Remaining: TArray<string>;
var
  mItem: TAtlasBulkItem;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FItems));
  mCount := 0;
  for mItem in FItems do
  begin
    if not mItem.Done then
    begin
      Result[mCount] := mItem.Key;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasBulkDialogPlan.HasPending: Boolean;
begin
  Result := NotDone(FItems) > 0;
end;

function TAtlasBulkDialogPlan.CanApply(const ACommand: string): Boolean;
begin
  Result := (FPhase = phReady) and FCheck.Valid and (FCheck.Answer.Text = ACommand) and HasPending;
end;

function TAtlasBulkDialogPlan.Start: TArray<string>;
begin
  FRows := PendingRows;
  FSteps := 0;
  FPhase := phRunning;
  Result := KeysAt(FItems, FRows);
end;

function TAtlasBulkDialogPlan.TakeStep(AIndex: Integer; const AItem: TAtlasBulkItem): Integer;
begin
  Result := -1;
  if (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  Result := FRows[AIndex];
  if AItem.Outcome <> TAtlasBulkOutcome.Open then
  begin
    FItems[Result] := AItem;
  end;
  FSteps := Max(FSteps, AIndex + 1);
end;

procedure TAtlasBulkDialogPlan.Finish(const AItems: TArray<TAtlasBulkItem>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AItems) do
  begin
    TakeStep(mIndex, AItems[mIndex]);
  end;
  FPhase := phReady;
  FRan := True;
end;

procedure TAtlasBulkDialogPlan.Halt;
begin
  if FPhase = phRunning then
  begin
    FPhase := phHalting;
  end;
end;

function TAtlasBulkDialogPlan.GetRunning: Boolean;
begin
  Result := FPhase <> phReady;
end;

function TAtlasBulkDialogPlan.GetHalting: Boolean;
begin
  Result := FPhase = phHalting;
end;

function TAtlasBulkDialogPlan.GetTotal: Integer;
begin
  Result := Length(FRows);
end;

function TAtlasBulkDialogPlan.HeadText: string;
var
  mPending: Integer;
begin
  mPending := NotDone(FItems);
  if mPending > cAtlasBulkMaxIssues then
  begin
    Result := TAtlasBulkDialogStrings.Fmt(TAtlasBulkDialogTextId.HeadLimit, [cAtlasBulkMaxIssues, mPending]);
  end
  else if FRequest.Source = '' then
  begin
    Result := TAtlasBulkDialogStrings.Count(TAtlasBulkDialogTextId.HeadOne, TAtlasBulkDialogTextId.HeadMany,
      Length(FItems));
  end
  else if Length(FItems) = 1 then
  begin
    Result := TAtlasBulkDialogStrings.Fmt(TAtlasBulkDialogTextId.HeadOneFrom, [FRequest.Source]);
  end
  else
  begin
    Result := TAtlasBulkDialogStrings.Fmt(TAtlasBulkDialogTextId.HeadManyFrom, [Length(FItems), FRequest.Source]);
  end;
  // Sobald ein Teil erledigt ist, gilt der nächste Lauf nur noch dem Rest; den nennt der Knopf.
  if (mPending > 1) and (mPending <= cAtlasBulkMaxIssues) and (mPending = Length(FItems)) then
  begin
    Result := Result + '. ' + TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.AppliesToAll);
  end;
end;

function TAtlasBulkDialogPlan.StatusText(const ACommand: string): string;
begin
  Result := '';
  if FCheck.Answer.Text <> ACommand then
  begin
    if ACommand.Trim <> '' then
    begin
      Result := TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.Checking);
    end;
  end
  else if FCheck.Valid then
  begin
    Result := string.Join(cSeparator, FCheck.Effects);
  end
  else
  begin
    Result := FCheck.Problem;
  end;
end;

function TAtlasBulkDialogPlan.IsProblem(const ACommand: string): Boolean;
begin
  Result := (FCheck.Answer.Text = ACommand) and not FCheck.Valid and (FCheck.Problem <> '');
end;

function TAtlasBulkDialogPlan.ApplyCaption: string;
var
  mCount: Integer;
begin
  mCount := Length(FRows);
  if not Running then
  begin
    mCount := Length(PendingRows);
  end;
  Result := TAtlasBulkDialogStrings.Count(TAtlasBulkDialogTextId.ApplyOne, TAtlasBulkDialogTextId.ApplyMany, mCount);
end;

function TAtlasBulkDialogPlan.CloseCaption: string;
var
  mText: TAtlasBulkDialogTextId;
begin
  mText := TAtlasBulkDialogTextId.Cancel;
  case FPhase of
    phRunning:
      mText := TAtlasBulkDialogTextId.Halt;
    phHalting:
      mText := TAtlasBulkDialogTextId.Halting;
    phReady:
      if FRan then
      begin
        mText := TAtlasBulkDialogTextId.Close;
      end;
  end;
  Result := TAtlasBulkDialogStrings.Text(mText);
end;

function TAtlasBulkDialogPlan.ProgressText: string;
begin
  Result := TAtlasBulkDialogStrings.Fmt(TAtlasBulkDialogTextId.Progress, [FSteps, Length(FRows)]);
end;

function TAtlasBulkDialogPlan.KeepsText: string;
var
  mText: TAtlasBulkDialogTextId;
  mCount: Integer;
begin
  mCount := NotDone(FItems);
  if mCount = 0 then
  begin
    Exit('');
  end;
  if mCount = CountOf(TAtlasBulkOutcome.Rejected) then
  begin
    mText := TAtlasBulkDialogTextId.KeepsRejectedMany;
    if mCount = 1 then
    begin
      mText := TAtlasBulkDialogTextId.KeepsRejectedOne;
    end;
  end
  else
  begin
    mText := TAtlasBulkDialogTextId.KeepsMany;
    if mCount = 1 then
    begin
      mText := TAtlasBulkDialogTextId.KeepsOne;
    end;
  end;
  Result := ' ' + TAtlasBulkDialogStrings.Text(mText);
end;

function TAtlasBulkDialogPlan.SummaryText: string;
const
  cOutcomes: array[0..4] of TAtlasBulkOutcome = (TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Unchanged,
    TAtlasBulkOutcome.Rejected, TAtlasBulkOutcome.Unclear, TAtlasBulkOutcome.Open);
  cTextIds: array[0..4] of TAtlasBulkDialogTextId = (TAtlasBulkDialogTextId.CountChanged,
    TAtlasBulkDialogTextId.CountUnchanged, TAtlasBulkDialogTextId.CountRejected, TAtlasBulkDialogTextId.CountUnclear,
    TAtlasBulkDialogTextId.CountOpen);
var
  mParts: TArray<string>;
  mIndex, mCount: Integer;
begin
  Result := '';
  if Running or not FRan then
  begin
    Exit;
  end;
  mParts := nil;
  for mIndex := Low(cOutcomes) to High(cOutcomes) do
  begin
    mCount := CountOf(cOutcomes[mIndex]);
    if mCount > 0 then
    begin
      mParts := mParts + [TAtlasBulkDialogStrings.Fmt(cTextIds[mIndex], [mCount])];
    end;
  end;
  Result := string.Join(cSeparator, mParts) + '.' + KeepsText;
end;

function TAtlasBulkDialogPlan.ResultText(ARow: Integer; const AReason: string): string;
const
  cWithReason: array[TAtlasBulkOutcome] of TAtlasBulkDialogTextId = (TAtlasBulkDialogTextId.Changed,
    TAtlasBulkDialogTextId.Changed, TAtlasBulkDialogTextId.Rejected, TAtlasBulkDialogTextId.Unclear,
    TAtlasBulkDialogTextId.Unchanged);
  cPlain: array[TAtlasBulkOutcome] of TAtlasBulkDialogTextId = (TAtlasBulkDialogTextId.Changed,
    TAtlasBulkDialogTextId.Changed, TAtlasBulkDialogTextId.RejectedPlain, TAtlasBulkDialogTextId.UnclearPlain,
    TAtlasBulkDialogTextId.Unchanged);
var
  mOutcome: TAtlasBulkOutcome;
begin
  Result := '';
  mOutcome := FItems[ARow].Outcome;
  if mOutcome = TAtlasBulkOutcome.Open then
  begin
    Exit;
  end;
  if AReason = '' then
  begin
    Result := TAtlasBulkDialogStrings.Text(cPlain[mOutcome]);
  end
  else
  begin
    Result := TAtlasBulkDialogStrings.Fmt(cWithReason[mOutcome], [AReason]);
  end;
end;

function TAtlasBulkDialogPlan.NamedKeys: string;
var
  mKeys: TArray<string>;
  mMore: Integer;
begin
  mKeys := Keys;
  mMore := Integer(Length(mKeys)) - cNamedKeys;
  Result := string.Join(cSeparator, Copy(mKeys, 0, cNamedKeys));
  if mMore > 0 then
  begin
    Result := Result + ' ' + TAtlasBulkDialogStrings.Count(TAtlasBulkDialogTextId.AskMoreOne,
      TAtlasBulkDialogTextId.AskMoreMany, mMore);
  end;
end;

function TAtlasBulkDialogPlan.Question(const ACommand: string): string;
var
  mLines: TArray<string>;
  mHead: string;
  mCount, mUnclear, mRow: Integer;
begin
  mCount := Length(PendingRows);
  if mCount = 1 then
  begin
    mHead := TAtlasBulkDialogStrings.Fmt(TAtlasBulkDialogTextId.AskOne, [ACommand]);
  end
  else
  begin
    mHead := TAtlasBulkDialogStrings.Fmt(TAtlasBulkDialogTextId.AskMany, [ACommand, mCount]);
  end;
  mLines := TArray<string>.Create(mHead, '', NamedKeys);
  mUnclear := 0;
  for mRow in PendingRows do
  begin
    if FItems[mRow].Outcome = TAtlasBulkOutcome.Unclear then
    begin
      Inc(mUnclear);
    end;
  end;
  if mUnclear > 0 then
  begin
    mLines := mLines + [TAtlasBulkDialogStrings.Count(TAtlasBulkDialogTextId.AskUnclearOne,
      TAtlasBulkDialogTextId.AskUnclearMany, mUnclear)];
  end;
  mLines := mLines + ['', TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.AskNoUndo)];
  Result := string.Join(sLineBreak, mLines);
end;

end.
