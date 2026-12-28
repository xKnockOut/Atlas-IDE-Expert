/// <summary>Fragen eines Eingabefelds für Abfragen an die Hilfe beim Tippen (#2438).</summary>
/// <remarks>
/// Kennt nur Text und Einfügemarke, kein Fenster:
/// - Gefragt wird, wenn 300 ms nichts getippt wurde; Strg+Leertaste wartet
///   nicht. Jede neue Eingabe bricht die laufende Frage ab, eine späte Antwort
///   verfällt (Generation).
/// - Answer gehört immer zum angezeigten Text: Beim Weitertippen gilt weiter, was
///   von der letzten Antwort noch passt (TAtlasQueryEditPlan.Carried).
/// - Den Ersatz einer Fehlerstelle nennt die Antwort selbst; sonst kostet er
///   eine Frage je Text und Stelle, nie solange noch eine Antwort aussteht.
/// Wartende Antworten halten das Objekt am Leben; Stop löst es vom Feld.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Requests;

interface

uses
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan;

type
  /// <summary>Tracker, bei dem das Feld fragt; False ohne Verbindung.</summary>
  TAtlasQueryTargetEvent = function(out ATarget: TAtlasTrackerTarget): Boolean of object;

  /// <summary>Fragt für ein Eingabefeld und hält die Antwort zum angezeigten Text.</summary>
  TAtlasQueryEditRequests = class(TInterfacedObject)
  public const
    /// <summary>Wartezeit nach dem letzten Tastendruck.</summary>
    cDelayMs = 300;
    /// <summary>Danach steht keine Antwort mehr aus: Ohne Verbindung kommt nie eine.</summary>
    cPatienceMs = 5000;
  private
    /// <summary>Hilfe beim Tippen; nil = aus.</summary>
    FAssist: IAtlasQueryAssist;
    /// <summary>Liefert den Tracker.</summary>
    FOnTarget: TAtlasQueryTargetEvent;
    /// <summary>Meldet eine angekommene Antwort.</summary>
    FOnAnswer: TNotifyEvent;
    /// <summary>Wartezeit; 0 = sofort fragen.</summary>
    FDelayMs: Integer;
    /// <summary>Entprellt; nil nach Stop.</summary>
    FTimer: TTimer;
    /// <summary>Zählt die Eingaben; Antworten auf frühere verfallen.</summary>
    FGeneration: Integer;
    /// <summary>Eine Frage wartet auf ihre Antwort.</summary>
    FWaiting: Boolean;
    /// <summary>Wann zuletzt gefragt wurde (TAtlasTicks).</summary>
    FAskedTick: UInt64;
    /// <summary>Die letzte Eingabe war Strg+Leertaste.</summary>
    FOnDemand: Boolean;
    /// <summary>Antwort zum angezeigten Text.</summary>
    FAnswer: TAtlasQueryAnswer;
    /// <summary>Ersatz je Fehlerstelle des Textes.</summary>
    FReplacements: TAtlasQueryReplacements;
    /// <summary>Wert von Waiting.</summary>
    function GetWaiting: Boolean;
    /// <summary>Wartezeit vorbei: fragen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Bricht Wartezeit und laufende Frage ab.</summary>
    procedure CancelRunning;
    /// <summary>Fragt zum angezeigten Text mit Einfügemarke ACaret; ohne Tracker nichts.</summary>
    procedure Ask(ACaret: Integer; const ADone: TAtlasQueryAnswerProc);
    /// <summary>Empfänger der Antwort zur jetzigen Eingabe.</summary>
    function AnswerProc: TAtlasQueryAnswerProc;
    /// <summary>Empfänger der Antwort zum Ersatz der Fehlerstelle ARange.</summary>
    function ReplacementProc(const ARange: TAtlasQueryRange): TAtlasQueryAnswerProc;
    /// <summary>Antwort AAnswer auf die Eingabe AGeneration übernehmen und melden, wenn sie noch zählt.</summary>
    procedure Answered(AGeneration: Integer; const AAnswer: TAtlasQueryAnswer);
    /// <summary>Ersatz der Fehlerstelle ARange aus AAnswer merken, wenn die Eingabe AGeneration noch zählt.
    /// </summary>
    procedure ReplacementAnswered(AGeneration: Integer; const ARange: TAtlasQueryRange;
      const AAnswer: TAtlasQueryAnswer);
  public
    /// <summary>AOnAnswer meldet jede Antwort zum angezeigten Text.</summary>
    constructor Create(const AOnAnswer: TNotifyEvent);
    /// <summary>Gibt den Zeitgeber frei, falls Stop ausblieb.</summary>
    destructor Destroy; override;
    /// <summary>Text AText mit Einfügemarke ACaret getippt; AOnDemand: Vorschläge mit Strg+Leertaste verlangt.
    /// </summary>
    procedure Typed(const AText: string; ACaret: Integer; AOnDemand: Boolean);
    /// <summary>Der Text ist jetzt AText, ohne dass jemand tippt: Antwort vergessen, nicht fragen.</summary>
    procedure Forget(const AText: string);
    /// <summary>Ersatz für die Fehlerstelle ARange von Answer; '' ohne. Fragt höchstens einmal je Text danach, die
    /// Antwort steht erst beim nächsten Aufruf bereit.</summary>
    function Replacement(const ARange: TAtlasQueryRange): string;
    /// <summary>Das Feld geht: abbrechen, nichts mehr melden.</summary>
    procedure Stop;
    /// <summary>Antwort zum angezeigten Text.</summary>
    property Answer: TAtlasQueryAnswer read FAnswer;
    /// <summary>Hilfe beim Tippen; nil = keine Fragen.</summary>
    property Assist: IAtlasQueryAssist read FAssist write FAssist;
    /// <summary>Wartezeit in Millisekunden; 0 = sofort fragen, so in Tests.</summary>
    property DelayMs: Integer read FDelayMs write FDelayMs;
    /// <summary>Steht eine Antwort noch aus?</summary>
    property Waiting: Boolean read GetWaiting;
    /// <summary>Wurde die Liste zuletzt mit Strg+Leertaste verlangt?</summary>
    property OnDemand: Boolean read FOnDemand;
    /// <summary>Liefert den Tracker; nil = keine Fragen.</summary>
    property OnTarget: TAtlasQueryTargetEvent read FOnTarget write FOnTarget;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Deadline;

{ TAtlasQueryEditRequests }

constructor TAtlasQueryEditRequests.Create(const AOnAnswer: TNotifyEvent);
begin
  inherited Create;
  FOnAnswer := AOnAnswer;
  FDelayMs := cDelayMs;
  FAnswer := TAtlasQueryAnswer.None('', 0);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasQueryEditRequests.Destroy;
begin
  FTimer.Free;
  inherited;
end;

function TAtlasQueryEditRequests.GetWaiting: Boolean;
begin
  Result := FWaiting and (TAtlasTicks.Since(FAskedTick) < cPatienceMs);
end;

procedure TAtlasQueryEditRequests.CancelRunning;
begin
  Inc(FGeneration);
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  if FWaiting and (FAssist <> nil) then
  begin
    FAssist.Cancel;
  end;
  FWaiting := False;
end;

procedure TAtlasQueryEditRequests.Typed(const AText: string; ACaret: Integer; AOnDemand: Boolean);
begin
  CancelRunning;
  FOnDemand := AOnDemand;
  FAnswer := TAtlasQueryEditPlan.Carried(FAnswer, AText, ACaret);
  // Der Zeitgeber fehlt nach Stop; ein leerer Text hat keine Fehler und geht nur auf Verlangen hinaus.
  if (FAssist = nil) or (FTimer = nil) or ((Trim(AText) = '') and not AOnDemand) then
  begin
    Exit;
  end;
  if AOnDemand or (FDelayMs <= 0) then
  begin
    Ask(ACaret, AnswerProc());
  end
  else
  begin
    FTimer.Interval := Cardinal(FDelayMs);
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasQueryEditRequests.Forget(const AText: string);
begin
  CancelRunning;
  FOnDemand := False;
  FAnswer := TAtlasQueryAnswer.None(AText, 0);
end;

procedure TAtlasQueryEditRequests.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  Ask(FAnswer.Caret, AnswerProc());
end;

procedure TAtlasQueryEditRequests.Ask(ACaret: Integer; const ADone: TAtlasQueryAnswerProc);
var
  mTarget: TAtlasTrackerTarget;
begin
  if (FAssist = nil) or not Assigned(FOnTarget) or not FOnTarget(mTarget) then
  begin
    Exit;
  end;
  FWaiting := True;
  FAskedTick := TAtlasTicks.Now;
  FAssist.Ask(mTarget, FAnswer.Text, ACaret, ADone);
end;

function TAtlasQueryEditRequests.AnswerProc: TAtlasQueryAnswerProc;
var
  mOwner: TAtlasQueryEditRequests;
  mKeep: IInterface;
  mGeneration: Integer;
begin
  // Eigene Routine: Die anonyme Methode hält nur diese Werte.
  mOwner := Self;
  mKeep := Self;
  mGeneration := FGeneration;
  Result :=
    procedure(const AAnswer: TAtlasQueryAnswer)
    begin
      if mKeep <> nil then
      begin
        mOwner.Answered(mGeneration, AAnswer);
      end;
    end;
end;

function TAtlasQueryEditRequests.ReplacementProc(const ARange: TAtlasQueryRange): TAtlasQueryAnswerProc;
var
  mOwner: TAtlasQueryEditRequests;
  mKeep: IInterface;
  mGeneration: Integer;
  mRange: TAtlasQueryRange;
begin
  mOwner := Self;
  mKeep := Self;
  mGeneration := FGeneration;
  mRange := ARange;
  Result :=
    procedure(const AAnswer: TAtlasQueryAnswer)
    begin
      if mKeep <> nil then
      begin
        mOwner.ReplacementAnswered(mGeneration, mRange, AAnswer);
      end;
    end;
end;

procedure TAtlasQueryEditRequests.Answered(AGeneration: Integer; const AAnswer: TAtlasQueryAnswer);
begin
  if (AGeneration <> FGeneration) or not TAtlasQueryEditPlan.BelongsTo(AAnswer, FAnswer.Text) then
  begin
    Exit;
  end;
  FWaiting := False;
  FAnswer := AAnswer;
  if Assigned(FOnAnswer) then
  begin
    FOnAnswer(Self);
  end;
end;

procedure TAtlasQueryEditRequests.ReplacementAnswered(AGeneration: Integer; const ARange: TAtlasQueryRange;
  const AAnswer: TAtlasQueryAnswer);
begin
  if (AGeneration <> FGeneration) or not TAtlasQueryEditPlan.BelongsTo(AAnswer, FAnswer.Text) then
  begin
    Exit;
  end;
  FWaiting := False;
  FReplacements.Put(AAnswer.Text, ARange, TAtlasQueryEditPlan.BestMatch(AAnswer, ARange));
end;

function TAtlasQueryEditRequests.Replacement(const ARange: TAtlasQueryRange): string;
begin
  if FReplacements.Find(FAnswer.Text, ARange, Result) then
  begin
    Exit;
  end;
  Result := TAtlasQueryEditPlan.BestMatch(FAnswer, ARange);
  if (Result = '') and not FWaiting and not ((FTimer <> nil) and FTimer.Enabled) then
  begin
    // Erst „keiner“ merken: Bleibt die Antwort aus, wird nicht noch einmal gefragt.
    FReplacements.Put(FAnswer.Text, ARange, '');
    Ask(TAtlasQueryEditPlan.ProbeCaret(ARange), ReplacementProc(ARange));
    FReplacements.Find(FAnswer.Text, ARange, Result);
  end;
end;

procedure TAtlasQueryEditRequests.Stop;
begin
  CancelRunning;
  FreeAndNil(FTimer);
  FAssist := nil;
  FOnTarget := nil;
  FOnAnswer := nil;
end;

end.
