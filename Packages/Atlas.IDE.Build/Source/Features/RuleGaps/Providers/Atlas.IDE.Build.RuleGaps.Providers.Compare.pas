/// <summary>Ablauf nach einem Delphi-Bau: Compilermeldungen abschnittsweise vom Server mit den Atlas-Befunden
/// vergleichen lassen.</summary>
/// <remarks>
/// Ablauf nach einem Delphi-Bau (#3933), ohne VCL und Open Tools API: Der Server vergleicht die Meldungen mit seinen
/// Befunden und speichert, was übrig bleibt (atlas.server.ruleGaps, "collect"). Er antwortet nach kurzer Zeit mit einem
/// Zwischenstand, damit er zwischendurch andere Anfragen beantwortet; der Ablauf schickt die Meldungen dann ab der
/// genannten Datei noch einmal, mit demselben Zeitpunkt. Mehrere Projekte einer Gruppe stehen Schlange.
/// Der Stand gilt für den letzten Bau. Kommt keine Antwort oder geht es nicht voran, endet der Ablauf mit Failed; der
/// nächste Bau versucht es wieder. Nach Close erreicht ihn keine Antwort mehr (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.RuleGaps.Providers.Compare;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  TAtlasRuleGapCompare = class(TInterfacedObject, IAtlasRuleGapCompare)
  private
    FServices: TAtlasRuleGapCompareServices;
    FState: TAtlasRuleGapState;
    FClosed: Boolean;
    /// <summary>Meldungen der wartenden Bauten; der erste läuft gerade.</summary>
    FQueue: TArray<TArray<TAtlasCompilerMessage>>;
    /// <summary>Summen über die Abschnitte des laufenden Baus.</summary>
    FTotal: TAtlasRuleGapStep;
    /// <summary>Schickt den Abschnitt ab FTotal.NextFile; ohne Server endet der Bau mit Failed.</summary>
    procedure Send;
    /// <summary>Antwort AText auf einen Abschnitt: weiter oder fertig.</summary>
    procedure Answered(const AText: string);
    /// <summary>Beendet den laufenden Bau mit AState, meldet ihn und beginnt den nächsten.</summary>
    procedure Finish(AState: TAtlasRuleGapState);
    /// <summary>Stand nach dem letzten Abschnitt: Unchecked, wenn keine Meldung verglichen wurde, weil ihre Regeln
    /// nicht laufen. Gezählt wird, was der Server verglichen hat: Folgefehler und F2063 zählt er nirgends.</summary>
    function StateOfTotal: TAtlasRuleGapState;
  public
    /// <summary>Ablauf mit den Diensten AServices; nur als IAtlasRuleGapCompare halten.</summary>
    constructor Create(const AServices: TAtlasRuleGapCompareServices);
    /// <inheritdoc/>
    procedure BuildDone(const AMessages: TArray<TAtlasCompilerMessage>);
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function State: TAtlasRuleGapState;
  end;

implementation

uses
  Atlas.IDE.Build.RuleGaps.Internals.Steps;

const
  /// <summary>Ein Abschnitt dauert höchstens die Zeit für eine Datei über dem Zeitfenster des Servers; die Grenze gilt
  /// einer hängenden Verbindung.</summary>
  cTimeoutMs = 60000;

/// <summary>Reicht die Antwort an ACompare, das bis dahin leben bleibt.</summary>
function AnswerTo(const ACompare: TAtlasRuleGapCompare): TProc<string>;
var
  mCompare: TAtlasRuleGapCompare;
  mKeep: IInterface;
begin
  mCompare := ACompare;
  mKeep := ACompare;
  Result :=
    procedure(AText: string)
    begin
      if mKeep <> nil then
      begin
        mCompare.Answered(AText);
      end;
    end;
end;

{ TAtlasRuleGapCompare }

constructor TAtlasRuleGapCompare.Create(const AServices: TAtlasRuleGapCompareServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasRuleGapCompare.Close;
begin
  FClosed := True;
  FQueue := nil;
  FServices := Default(TAtlasRuleGapCompareServices);
  FState := TAtlasRuleGapState.None;
end;

function TAtlasRuleGapCompare.State: TAtlasRuleGapState;
begin
  Result := FState;
end;

procedure TAtlasRuleGapCompare.BuildDone(const AMessages: TArray<TAtlasCompilerMessage>);
var
  mMessages: TArray<TAtlasCompilerMessage>;
begin
  if FClosed then
  begin
    Exit;
  end;
  mMessages := TAtlasRuleGapSteps.Comparable(AMessages);
  if mMessages = nil then
  begin
    // Ein Bau ohne Meldungen hat keine Lücken; ein laufender Abgleich behält seinen Stand.
    if FQueue = nil then
    begin
      FState := TAtlasRuleGapState.Done;
    end;
    Exit;
  end;
  SetLength(FQueue, Length(FQueue) + 1);
  FQueue[High(FQueue)] := mMessages;
  if Length(FQueue) = 1 then
  begin
    FTotal := Default(TAtlasRuleGapStep);
    Send;
  end;
end;

procedure TAtlasRuleGapCompare.Send;
var
  mVersion: string;
begin
  FState := TAtlasRuleGapState.Running;
  mVersion := '';
  if Assigned(FServices.DelphiVersion) then
  begin
    mVersion := FServices.DelphiVersion();
  end;
  if not (Assigned(FServices.Run) and FServices.Run(TAtlasRuleGapSteps.cCommand,
    TAtlasRuleGapSteps.CollectArguments(FQueue[0], mVersion, FTotal.NextFile, FTotal.Date), cTimeoutMs,
    AnswerTo(Self))) then
  begin
    Finish(TAtlasRuleGapState.Failed);
  end;
end;

procedure TAtlasRuleGapCompare.Answered(const AText: string);
var
  mStep: TAtlasRuleGapStep;
begin
  if FClosed or (FQueue = nil) then
  begin
    Exit;
  end;
  if not TAtlasRuleGapSteps.ReadStep(AText, mStep) then
  begin
    Finish(TAtlasRuleGapState.Failed);
    Exit;
  end;
  // Ohne Fortschritt liefe der Ablauf endlos.
  if (mStep.NextFile < mStep.Files) and (mStep.NextFile <= FTotal.NextFile) then
  begin
    Finish(TAtlasRuleGapState.Failed);
    Exit;
  end;
  FTotal.Found := FTotal.Found + mStep.Found;
  FTotal.Unchecked := FTotal.Unchecked + mStep.Unchecked;
  FTotal.Compared := FTotal.Compared + mStep.Compared;
  FTotal.NextFile := mStep.NextFile;
  FTotal.Files := mStep.Files;
  FTotal.Date := mStep.Date;
  if mStep.NextFile < mStep.Files then
  begin
    Send;
  end
  else
  begin
    Finish(StateOfTotal);
  end;
end;

function TAtlasRuleGapCompare.StateOfTotal: TAtlasRuleGapState;
begin
  if (FTotal.Unchecked > 0) and (FTotal.Compared = 0) then
  begin
    Result := TAtlasRuleGapState.Unchecked;
  end
  else
  begin
    Result := TAtlasRuleGapState.Done;
  end;
end;

procedure TAtlasRuleGapCompare.Finish(AState: TAtlasRuleGapState);
var
  mFound: Integer;
begin
  mFound := FTotal.Found;
  FTotal := Default(TAtlasRuleGapStep);
  FQueue := Copy(FQueue, 1, Length(FQueue) - 1);
  FState := AState;
  if Assigned(FServices.Finished) then
  begin
    FServices.Finished(AState, mFound);
  end;
  // Finished kann den Ablauf beendet haben; dann ist die Schlange leer.
  if FQueue <> nil then
  begin
    Send;
  end;
end;

end.
