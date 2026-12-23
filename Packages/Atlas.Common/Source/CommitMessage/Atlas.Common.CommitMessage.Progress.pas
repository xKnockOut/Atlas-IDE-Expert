/// <summary>Fortschritt beim Vorschlag einer Commit-Nachricht (#2587) und der Aufteilung in Commits (#2589).
/// </summary>
/// <remarks>Beides rechnet bei Hunderten Dateien länger als eine Anfrage an den Server dauern darf. Wer rechnet, meldet
/// deshalb je Datei, wie weit er ist; wer den Auftrag führt, kann dabei mit einer Ausnahme abbrechen.</remarks>
unit Atlas.Common.CommitMessage.Progress;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Was gerade geschieht: Stände lesen, Blöcke ihren Routinen zuordnen, Nachrichten bilden.</summary>
  TCommitStage = (Reading, Symbols, Messages);
{$SCOPEDENUMS OFF}

  /// <summary>Meldet, dass ADone von ATotal Dateien im Schritt AStage fertig sind; eine Ausnahme bricht ab.</summary>
  TCommitStep = reference to procedure(AStage: TCommitStage; ADone, ATotal: Integer);

  /// <summary>Hilfen für den Fortschritt.</summary>
  TCommitProgress = class
  public
    /// <summary>Ruft AStep, wenn es ihn gibt.</summary>
    class procedure Report(const AStep: TCommitStep; AStage: TCommitStage; ADone, ATotal: Integer); static;
    /// <summary>Schritt für einen Teil der Arbeit: AStep mit ADone schon fertigen und ATotal Dateien insgesamt; nil
    /// ohne AStep.</summary>
    class function Part(const AStep: TCommitStep; ADone, ATotal: Integer): TCommitStep; static;
  end;

implementation

{ TCommitProgress }

class procedure TCommitProgress.Report(const AStep: TCommitStep; AStage: TCommitStage; ADone, ATotal: Integer);
begin
  if Assigned(AStep) then
  begin
    AStep(AStage, ADone, ATotal);
  end;
end;

class function TCommitProgress.Part(const AStep: TCommitStep; ADone, ATotal: Integer): TCommitStep;
var
  mStep: TCommitStep;
begin
  Result := nil;
  if not Assigned(AStep) then
  begin
    Exit;
  end;
  mStep := AStep;
  Result :=
    procedure(AStage: TCommitStage; APartDone, APartTotal: Integer)
    begin
      mStep(AStage, ADone + APartDone, ATotal);
    end;
end;

end.
