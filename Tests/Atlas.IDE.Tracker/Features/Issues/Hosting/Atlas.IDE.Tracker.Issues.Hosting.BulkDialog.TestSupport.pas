/// <summary>Hilfen für die Tests des Dialogs „Befehl auf mehrere Issues“ (#3804): Auswahl und Sitzung ohne Netz.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.TestSupport;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog;

type
  /// <summary>Sitzung, deren Antworten der Test gibt; merkt sich, was der Dialog verlangt.</summary>
  TFakeBulkSession = class(TInterfacedObject, IAtlasBulkSession)
  private
    /// <summary>Aufrufe in ihrer Reihenfolge.</summary>
    FCalls: TArray<string>;
    /// <summary>Empfänger der offenen Prüfung; nil ohne.</summary>
    FOnCheck: TAtlasCommandCheckProc;
    /// <summary>Empfänger der Schritte des Laufs.</summary>
    FOnStep: TAtlasBulkStepProc;
    /// <summary>Empfänger des Ergebnisses; nil ohne Lauf.</summary>
    FOnDone: TAtlasBulkDoneProc;
    /// <summary>Kennungen des letzten Laufs.</summary>
    FKeys: TArray<string>;
  public
    /// <summary>Leert die Listen (Leckmessung).</summary>
    destructor Destroy; override;
    { IAtlasBulkSession }
    /// <inheritdoc/>
    procedure Check(const AKeys: TArray<string>; const ACommand: string; ACaret: Integer;
      const ADone: TAtlasCommandCheckProc);
    /// <inheritdoc/>
    procedure CancelCheck;
    /// <inheritdoc/>
    procedure Run(const AKeys: TArray<string>; const ACheck: TAtlasCommandCheck; const AStep: TAtlasBulkStepProc;
      const ADone: TAtlasBulkDoneProc);
    /// <inheritdoc/>
    procedure Halt;
    /// <inheritdoc/>
    function Reason(const AItem: TAtlasBulkItem): string;
    /// <summary>Beantwortet die offene Prüfung.</summary>
    procedure AnswerCheck(const ACheck: TAtlasCommandCheck);
    /// <summary>Meldet das Issue an der Stelle AIndex des Laufs mit AOutcome.</summary>
    procedure Step(AIndex: Integer; AOutcome: TAtlasBulkOutcome);
    /// <summary>Beendet den Lauf mit AOutcomes; fehlende gelten als nicht begonnen.</summary>
    procedure Finish(const AOutcomes: TArray<TAtlasBulkOutcome>);
    /// <summary>Wartet eine Prüfung auf ihre Antwort?</summary>
    function Asking: Boolean;
    /// <summary>Letzter Aufruf; '' ohne.</summary>
    function LastCall: string;
    /// <summary>Was der Dialog verlangt hat, z. B. „check ATL-1,ATL-2: tag x“.</summary>
    property Calls: TArray<string> read FCalls;
  end;

/// <summary>Auswahl aus „Mir zugewiesen“ mit den Issues ATL-1 bis ATL-ACount.</summary>
function BulkRequest(ACount: Integer): TAtlasBulkRequest;
/// <summary>Issue AKey mit AOutcome.</summary>
function BulkItem(const AKey: string; AOutcome: TAtlasBulkOutcome): TAtlasBulkItem;
/// <summary>Gültiger Befehl ACommand mit einer Wirkung.</summary>
function ValidCheck(const ACommand: string): TAtlasCommandCheck;
/// <summary>Abgelehnter Befehl ACommand mit dem Grund AProblem.</summary>
function BadCheck(const ACommand, AProblem: string): TAtlasCommandCheck;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport;

{ TFakeBulkSession }

destructor TFakeBulkSession.Destroy;
begin
  FCalls := nil;
  FKeys := nil;
  inherited;
end;

function TFakeBulkSession.LastCall: string;
begin
  Result := '';
  if FCalls <> nil then
  begin
    Result := FCalls[High(FCalls)];
  end;
end;

procedure TFakeBulkSession.Check(const AKeys: TArray<string>; const ACommand: string; ACaret: Integer;
  const ADone: TAtlasCommandCheckProc);
begin
  FCalls := FCalls + [Format('check %s: %s|%d', [string.Join(',', AKeys), ACommand, ACaret])];
  FOnCheck := ADone;
end;

procedure TFakeBulkSession.CancelCheck;
begin
  FCalls := FCalls + ['cancel'];
  FOnCheck := nil;
end;

procedure TFakeBulkSession.Run(const AKeys: TArray<string>; const ACheck: TAtlasCommandCheck;
  const AStep: TAtlasBulkStepProc; const ADone: TAtlasBulkDoneProc);
begin
  FCalls := FCalls + [Format('run %s: %s', [string.Join(',', AKeys), ACheck.Answer.Text])];
  FKeys := AKeys;
  FOnStep := AStep;
  FOnDone := ADone;
end;

procedure TFakeBulkSession.Halt;
begin
  FCalls := FCalls + ['halt'];
end;

function TFakeBulkSession.Reason(const AItem: TAtlasBulkItem): string;
begin
  Result := '';
  if AItem.Outcome in [TAtlasBulkOutcome.Rejected, TAtlasBulkOutcome.Unclear] then
  begin
    Result := 'Grund ' + AItem.Key;
  end;
end;

procedure TFakeBulkSession.AnswerCheck(const ACheck: TAtlasCommandCheck);
var
  mDone: TAtlasCommandCheckProc;
begin
  mDone := FOnCheck;
  FOnCheck := nil;
  if Assigned(mDone) then
  begin
    mDone(ACheck);
  end;
end;

procedure TFakeBulkSession.Step(AIndex: Integer; AOutcome: TAtlasBulkOutcome);
begin
  FOnStep(AIndex, BulkItem(FKeys[AIndex], AOutcome));
end;

procedure TFakeBulkSession.Finish(const AOutcomes: TArray<TAtlasBulkOutcome>);
var
  mItems: TArray<TAtlasBulkItem>;
  mDone: TAtlasBulkDoneProc;
  mIndex: Integer;
begin
  mItems := nil;
  SetLength(mItems, Length(FKeys));
  for mIndex := 0 to High(FKeys) do
  begin
    mItems[mIndex] := TAtlasBulkItem.Create(FKeys[mIndex]);
    if mIndex <= High(AOutcomes) then
    begin
      mItems[mIndex] := BulkItem(FKeys[mIndex], AOutcomes[mIndex]);
    end;
  end;
  mDone := FOnDone;
  FOnStep := nil;
  FOnDone := nil;
  mDone(mItems);
end;

function TFakeBulkSession.Asking: Boolean;
begin
  Result := Assigned(FOnCheck);
end;

function BulkRequest(ACount: Integer): TAtlasBulkRequest;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasBulkRequest);
  Result.Source := 'Mir zugewiesen';
  Result.Target := YouTrackTarget;
  SetLength(Result.Issues, ACount);
  for mIndex := 0 to High(Result.Issues) do
  begin
    Result.Issues[mIndex] := TAtlasBulkIssue.Create(Format('ATL-%d', [mIndex + 1]),
      Format('Titel %d', [mIndex + 1]));
  end;
end;

function BulkItem(const AKey: string; AOutcome: TAtlasBulkOutcome): TAtlasBulkItem;
begin
  Result := TAtlasBulkItem.Create(AKey);
  Result.Outcome := AOutcome;
end;

function ValidCheck(const ACommand: string): TAtlasCommandCheck;
begin
  Result := TAtlasCommandCheck.None(ACommand, Length(ACommand));
  Result.Valid := True;
  Result.Effects := TArray<string>.Create('Sprint: „Sprint 12“', 'Zustand: „Offen“');
end;

function BadCheck(const ACommand, AProblem: string): TAtlasCommandCheck;
begin
  Result := TAtlasCommandCheck.None(ACommand, Length(ACommand));
  Result.Problem := AProblem;
end;

end.
