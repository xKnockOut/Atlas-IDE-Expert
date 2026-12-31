/// <summary>Warteschlange der Abfragen für eigene Kacheln: eine zur Zeit, mit Nummern, Verwerfen und Ende.</summary>
/// <remarks>
/// Abfragen für eigene Kacheln der Willkommensseite (#3807), Teil des Trackers, ohne IDE, Netz und Threads.
/// TAtlasIssueQueryRuns nummeriert die Anfragen (IAtlasIssueQueryStep) und führt sie nacheinander aus; Hintergrund
/// und Rückkehr in den Hauptthread bringt der Aufrufer als TAtlasIssueQueryRunner mit.
/// - Der Rückruf (Deliver) kommt genau einmal und nie schon während Add, weil auch Anfragen ohne Netz über den
///   Hintergrund laufen.
/// - Nach Cancel bzw. Stop kommt keiner mehr, auch wenn das Ende der Arbeit schon eingereiht war. Die laufende
///   Arbeit wird abgebrochen (Abort); die nächste beginnt erst nach ihrem Ende.
/// - Welche Art Anfrage läuft, weiß die Warteschlange nicht: Gespeicherte Suchen (#2439) laufen als weitere Umsetzung
///   von IAtlasIssueQueryStep über dieselben Nummern.
/// Alle Methoden im Hauptthread, nur Execute im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueQueryRuns;

interface

uses
  System.SysUtils;

type
  /// <summary>AWork im Hintergrund ausführen und danach ADone im Hauptthread, nie schon während des Aufrufs. ADone
  /// muss immer kommen, sonst beginnt keine weitere Anfrage. False, wenn nichts gestartet wurde; nur dann kommt es
  /// nie.</summary>
  TAtlasIssueQueryRunner = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Eine Anfrage der Warteschlange.</summary>
  IAtlasIssueQueryStep = interface
    ['{5A0C3E72-9D41-4B8F-8E16-C27F4D90B3A5}']
    /// <summary>Die Arbeit, im Hintergrund; fängt ihre Fehler selbst.</summary>
    procedure Execute;
    /// <summary>Laufende Arbeit abbrechen und den Rückruf des Aufrufers freigeben, im Hauptthread; danach kommt kein
    /// Deliver mehr. Bis zum Ende der Arbeit kann der Aufrufer schon entladen sein.</summary>
    procedure Abort;
    /// <summary>Ergebnis an den Aufrufer, im Hauptthread.</summary>
    procedure Deliver;
  end;

  /// <summary>Anfrage in der Warteschlange mit ihrer Nummer.</summary>
  TAtlasIssueQueryRun = record
    /// <summary>Nummer, größer 0; 0 = keine Anfrage.</summary>
    Number: Integer;
    /// <summary>Die Anfrage; nil = keine bzw. verworfen.</summary>
    Step: IAtlasIssueQueryStep;
  end;

  /// <summary>Führt Anfragen nacheinander aus.</summary>
  TAtlasIssueQueryRuns = class
  private
    /// <summary>Hintergrund und Rückkehr in den Hauptthread.</summary>
    FRunner: TAtlasIssueQueryRunner;
    /// <summary>Laufende Anfrage; ohne Step ist sie verworfen, ihr Ende steht aber noch aus.</summary>
    FRunning: TAtlasIssueQueryRun;
    /// <summary>Wartende Anfragen in ihrer Reihenfolge.</summary>
    FWaiting: TArray<TAtlasIssueQueryRun>;
    /// <summary>Zuletzt vergebene Nummer.</summary>
    FLastNumber: Integer;
    /// <summary>Stop war da.</summary>
    FStopped: Boolean;
    /// <summary>Die erste wartende Anfrage beginnen, wenn keine läuft.</summary>
    procedure StartNext;
    /// <summary>Ende der Arbeit von ANumber: nächste beginnen, dann das Ergebnis zustellen.</summary>
    procedure Finished(ANumber: Integer);
    /// <summary>Ruft Finished mit ANumber.</summary>
    function DoneOf(ANumber: Integer): TProc;
  public
    /// <summary>Leere Warteschlange über ARunner.</summary>
    constructor Create(const ARunner: TAtlasIssueQueryRunner);
    /// <summary>Verwirft wie Stop. ARunner darf danach kein Ende mehr melden.</summary>
    destructor Destroy; override;
    /// <summary>AStep einreihen und bei freier Warteschlange beginnen; Ergebnis ist die Nummer für Cancel. Nach Stop
    /// geschieht nichts mehr.</summary>
    function Add(const AStep: IAtlasIssueQueryStep): Integer;
    /// <summary>Anfrage ANumber verwerfen; unbekannte und fertige Nummern: nichts.</summary>
    procedure Cancel(ANumber: Integer);
    /// <summary>Alles verwerfen; danach beginnt nichts mehr und kein Rückruf kommt.</summary>
    procedure Stop;
  end;

implementation

/// <summary>Die Arbeit von AStep; hält die Anfrage bis zu ihrem Ende.</summary>
function WorkOf(const AStep: IAtlasIssueQueryStep): TProc;
var
  mStep: IAtlasIssueQueryStep;
begin
  mStep := AStep;
  Result :=
    procedure
    begin
      mStep.Execute;
    end;
end;

{ TAtlasIssueQueryRuns }

constructor TAtlasIssueQueryRuns.Create(const ARunner: TAtlasIssueQueryRunner);
begin
  inherited Create;
  FRunner := ARunner;
  FRunning := Default(TAtlasIssueQueryRun);
end;

destructor TAtlasIssueQueryRuns.Destroy;
begin
  Stop;
  inherited Destroy;
end;

function TAtlasIssueQueryRuns.DoneOf(ANumber: Integer): TProc;
var
  mNumber: Integer;
begin
  mNumber := ANumber;
  Result :=
    procedure
    begin
      Finished(mNumber);
    end;
end;

function TAtlasIssueQueryRuns.Add(const AStep: IAtlasIssueQueryStep): Integer;
var
  mRun: TAtlasIssueQueryRun;
begin
  Inc(FLastNumber);
  Result := FLastNumber;
  if FStopped then
  begin
    Exit;
  end;
  mRun.Number := FLastNumber;
  mRun.Step := AStep;
  FWaiting := FWaiting + [mRun];
  StartNext;
end;

procedure TAtlasIssueQueryRuns.StartNext;
begin
  if (FRunning.Number > 0) or (Length(FWaiting) = 0) then
  begin
    Exit;
  end;
  FRunning := FWaiting[0];
  Delete(FWaiting, 0, 1);
  if not FRunner(WorkOf(FRunning.Step), DoneOf(FRunning.Number)) then
  begin
    // Der Hintergrund ist schon beendet: Auch die übrigen begännen nicht mehr.
    FRunning := Default(TAtlasIssueQueryRun);
    FWaiting := nil;
  end;
end;

procedure TAtlasIssueQueryRuns.Finished(ANumber: Integer);
var
  mStep: IAtlasIssueQueryStep;
begin
  // Nach Stop läuft keine mehr: Ein schon eingereihtes Ende gehört zu niemandem.
  if FRunning.Number <> ANumber then
  begin
    Exit;
  end;
  mStep := FRunning.Step;
  FRunning := Default(TAtlasIssueQueryRun);
  // Vor dem Rückruf: Eine Ausnahme darin hält die nächste Anfrage nicht auf, und er darf dieses Objekt freigeben.
  StartNext;
  if mStep <> nil then
  begin
    mStep.Deliver;
  end;
end;

procedure TAtlasIssueQueryRuns.Cancel(ANumber: Integer);
var
  mStep: IAtlasIssueQueryStep;
  mIndex: Integer;
begin
  if (ANumber > 0) and (FRunning.Number = ANumber) then
  begin
    mStep := FRunning.Step;
    FRunning.Step := nil;
    if mStep <> nil then
    begin
      mStep.Abort;
    end;
    Exit;
  end;
  for mIndex := High(FWaiting) downto 0 do
  begin
    if FWaiting[mIndex].Number = ANumber then
    begin
      Delete(FWaiting, mIndex, 1);
    end;
  end;
end;

procedure TAtlasIssueQueryRuns.Stop;
begin
  FStopped := True;
  FWaiting := nil;
  Cancel(FRunning.Number);
  FRunning := Default(TAtlasIssueQueryRun);
end;

end.
